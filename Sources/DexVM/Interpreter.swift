// Interpreter.swift — Dalvik の命令を 1 つずつ実行する
//
// レジスタの決まり（Runtime.swift の説明も参照）:
//   ・数を書くときは p に書き、r にオブジェクトが残っていれば消す
//   ・オブジェクトを書くときは r に書き、p には「null なら 0、そうでなければ 1」を書く
//     → if-eqz などは p だけ見ればよい（数でもオブジェクトでも同じ命令が使われるため）
//   ・long・double は 2 つのレジスタを使う決まりだが、値は先頭の 1 つ（64 ビット）に入れる

extension VM {

    /// m を呼ぶ。引数はスタックの argBase から並んでいる（Swift から呼ぶとき）
    public func call(_ m: VMMethod, argBase: Int) throws {
        #if STACKPROBE
        if let t = curThread, t.stackTop != 0 {
            var mark = 0
            let a = withUnsafeMutablePointer(to: &mark) { UInt(bitPattern: $0) }
            if a < t.stackLow {
                let before = t.stackTop &- t.stackLow, after = t.stackTop &- a
                t.stackLow = a
                for th in [64 << 10, 128 << 10, 256 << 10, 512 << 10, 1 << 20, 2 << 20, 4 << 20] where t.stackLow != a || true {
                    if (before < UInt(th) || before == UInt.max &- t.stackTop &+ 1) && after >= UInt(th) {
                        log("[stackprobe] \(t.name): \(after / 1024) KB（深さ \(depth)）")
                    }
                }
            }
            if argBase > t.maxSp { t.maxSp = argBase }
        }
        #endif
        if let code = m.code {
            ensureRegs(argBase &+ code.registersSize &+ 64)
            let shift = code.registersSize - code.insSize
            if shift > 0 {
                // 引数を「レジスタの後ろの方」へずらす（後ろから写す）
                var i = m.argRegs - 1
                while i >= 0 {
                    p[argBase + shift + i] = p[argBase + i]
                    r[argBase + shift + i] = r[argBase + i]
                    i -= 1
                }
            }
            try execute(m, base: argBase)
        } else if let n = m.native {
            let saved = sp
            sp = argBase + m.argRegs
            defer { sp = saved }
            try n(self, argBase)
        } else {
            throw try makeThrow("Ljava/lang/AbstractMethodError;", m.fullName)
        }
    }

    /// 本物モード: Swift で作った組み込みのクラス（java.lang.Short など）に無いメソッドは、libcore の本物の中身を借りる
    /// （フィールドは組み込みの方のものを使う。value など名前が同じなら、そのまま動く）
    func libcoreFallback(_ cls: VMClass, _ key: String) -> VMMethod? {
        guard VM.realFramework else { return nil }
        var k: VMClass? = cls
        while let c = k {
            if c.dex == nil, let (dex, def) = shadowIndex[c.name] ?? dexClassIndex[c.name] {
                for em in def.directMethods + def.virtualMethods where em.access & 0x0100 == 0 {
                    let name = dex.methodName(em.methodIdx), desc = dex.methodDesc(em.methodIdx)
                    guard name + desc == key, let code = em.code else { continue }
                    let m = VMMethod(name: name, desc: desc, owner: c, access: em.access, code: code, native: nil, dex: dex)
                    c.methods[key] = m
                    for x in classes.values { x.virtualCache[key] = nil }
                    if !m.isStatic && !m.isPrivate { buildVTable(c) }
                    warnOnce("libcore の中身を借りた: \(c.name)->\(key)")
                    return m
                }
            }
            k = c.superClass
        }
        return nil
    }

    /// にせのシステム（dexvm.sys.*）の、まだ書いていないメソッド: 空の答え（0・false・null）を返し、名前を 1 回だけログに出す
    func sysDefault(_ cls: VMClass, _ key: String) -> Bool {
        var c: VMClass? = cls
        while let k = c, !k.name.hasPrefix("Ldexvm/sys/") { c = k.superClass }
        guard let k = c else { return false }
        let name = k.name + "->" + key
        if !sysMissing.contains(name) { sysMissing.insert(name); log("[sys] 未実装: \(name)") }
        retP = 0; retR = nil
        // 戻り値が配列・List・Map などのときは、null ではなく空の入れ物を返す（null だと呼んだ側が落ちることが多い）
        if let close = key.lastIndex(of: ")") {
            let rt = String(key[key.index(after: close)...])
            retR = try? sysEmpty(rt)
            retP = retR == nil ? 0 : 1
        }
        return true
    }

    /// 型の説明（[I や Ljava/util/List; など）に合う空の値を作る。作れない型は nil
    func sysEmpty(_ rt: String) throws -> VMObject? {
        if rt.hasPrefix("[") { return try newArray(rt, 0) }
        func make(_ cls: String) throws -> VMObject? {
            let c = try findClass(cls)
            try ensureInit(c)
            guard let ctor = c.findMethod("<init>()V") else { return nil }
            let o = newObject(c)
            try invoke(ctor, args: [.ref(o)])
            return o
        }
        switch rt {
        case "Ljava/util/List;", "Ljava/util/Collection;", "Ljava/lang/Iterable;", "Ljava/util/ArrayList;":
            return try make("Ljava/util/ArrayList;")
        case "Ljava/util/Map;", "Ljava/util/HashMap;":
            return try make("Ljava/util/HashMap;")
        case "Ljava/util/Set;", "Ljava/util/HashSet;":
            return try make("Ljava/util/HashSet;")
        case "Landroid/content/pm/ParceledListSlice;":
            let c = try findClass(rt)
            try ensureInit(c)
            guard let m = c.findMethod("emptyList()Landroid/content/pm/ParceledListSlice;") else { return nil }
            try invoke(m, args: [])
            return retR
        case "Ljava/lang/String;", "Ljava/lang/CharSequence;":
            return nil
        default:
            return nil
        }
    }

    // MARK: - 解決（dex の番号 → クラス・メソッド・フィールド）

    @inline(__always)
    func resolveClass(_ dc: DexCache, _ dex: DexFile, _ idx: Int) throws -> VMClass {
        if let c = dc.classes[idx] { return c }
        let c = try findClass(dex.types[idx])
        dc.classes[idx] = c
        return c
    }

    @inline(__always)
    func resolveMethod(_ dc: DexCache, _ dex: DexFile, _ idx: Int) throws -> VMMethod {
        if let m = dc.methods[idx] { return m }
        let c = try findClass(dex.methodClass(idx))
        let key = dex.methodName(idx) + dex.methodDesc(idx)
        guard let m = c.findMethod(key) ?? libcoreFallback(c, key) ?? stubMethod(c, key) else {
            let full = "\(c.name)->\(key)"
            warnOnce("未実装のメソッド: \(full)")
            throw try makeThrow("Ljava/lang/NoSuchMethodError;", full)
        }
        dc.methods[idx] = m
        return m
    }

    @inline(__always)
    func resolveField(_ dc: DexCache, _ dex: DexFile, _ idx: Int) throws -> VMField {
        if let f = dc.fields[idx] { return f }
        let fr = dex.fields[idx]
        let c = try findClass(dex.types[fr.classIdx])
        let name = dex.strings[fr.nameIdx]
        guard let f = c.findField(name) else {
            let full = "\(c.name)->\(name)"
            warnOnce("未実装のフィールド: \(full)")
            throw try makeThrow("Ljava/lang/NoSuchFieldError;", full)
        }
        if f.isStatic && name == "CASE_INSENSITIVE_ORDER" && c.name == "Ljava/lang/String;" && f.owner.sr[f.slot] == nil {
            // 本物モードは libcore の本物（String$CaseInsensitiveComparator）、前のモードは自前の dexvm.CaseInsensitiveOrder
            let k = try findClass(VM.realFramework ? "Ljava/lang/String$CaseInsensitiveComparator;" : "Ldexvm/CaseInsensitiveOrder;"); try ensureInit(k)
            let o = newObject(k)
            if let m = k.findMethod("<init>()V") { _ = try invoke(m, args: [.ref(o)]) }
            f.owner.sr[f.slot] = o
        }
        dc.fields[idx] = f
        return f
    }

    @inline(__always)
    func resolveString(_ dc: DexCache, _ dex: DexFile, _ idx: Int) -> VMString {
        if let s = dc.strings[idx] { return s }
        let s = intern(dex.stringsUTF16[idx])
        dc.strings[idx] = s
        return s
    }

    // MARK: - 例外の受け止め先を探す

    func findHandler(_ code: DexCode, _ dc: DexCache, _ dex: DexFile, pc: Int, exc: VMObject) -> Int? {
        for t in code.tries where pc >= t.start && pc < t.end {
            for h in t.handlers {
                if let c = try? resolveClass(dc, dex, h.typeIdx), exc.cls.isSubclass(of: c) { return h.addr }
            }
            if let a = t.catchAll { return a }
            return nil
        }
        return nil
    }

    // MARK: - NullPointerException の説明（本物の ART と同じ文）

    static func prettyType(_ t: String) -> String {
        var dims = 0; var s = Substring(t)
        while s.first == "[" { dims += 1; s = s.dropFirst() }
        var base: String
        switch s {
        case "V": base = "void"; case "Z": base = "boolean"; case "B": base = "byte"; case "S": base = "short"
        case "C": base = "char"; case "I": base = "int"; case "J": base = "long"; case "F": base = "float"; case "D": base = "double"
        default:
            base = String(s.dropFirst().dropLast().map { $0 == "/" ? "." : $0 })
        }
        return base + String(repeating: "[]", count: dims)
    }

    static func paramTypes(_ desc: String) -> (params: [String], ret: String) {
        var ps: [String] = []
        let a = Array(desc.utf8); var i = 1
        while i < a.count && a[i] != 0x29 {
            let st = i
            while a[i] == 0x5b { i += 1 }
            if a[i] == 0x4c { while a[i] != 0x3b { i += 1 } }
            i += 1
            ps.append(String(decoding: a[st..<i], as: UTF8.self))
        }
        return (ps, String(decoding: a[(i + 1)...], as: UTF8.self))
    }

    func npeMessage(_ dex: DexFile, _ insn: UInt16, _ idx: Int) -> String? {
        let op = Int(insn & 0xff)
        func method(_ kind: String) -> String {
            guard idx < dex.methods.count else { return "Attempt to invoke \(kind) method on a null object reference" }
            let (ps, ret) = VM.paramTypes(dex.methodDesc(idx))
            let sig = "\(VM.prettyType(ret)) \(VM.prettyType(dex.methodClass(idx))).\(dex.methodName(idx))(\(ps.map { VM.prettyType($0) }.joined(separator: ", ")))"
            return "Attempt to invoke \(kind) method '\(sig)' on a null object reference"
        }
        func field(_ verb: String) -> String {
            guard idx < dex.fields.count else { return "Attempt to \(verb) field on a null object reference" }
            let f = dex.fields[idx]
            return "Attempt to \(verb) field '\(VM.prettyType(dex.types[f.typeIdx])) \(VM.prettyType(dex.types[f.classIdx])).\(dex.strings[f.nameIdx])' on a null object reference"
        }
        switch op {
        case 0x6e, 0x74: return method("virtual")
        case 0x6f, 0x75: return method("super")
        case 0x70, 0x76: return method("direct")
        case 0x72, 0x78: return method("interface")
        case 0x52...0x58: return field("read from")
        case 0x59...0x5f: return field("write to")
        case 0x44...0x4a: return "Attempt to read from null array"
        case 0x4b...0x51: return "Attempt to write to null array"
        case 0x21: return "Attempt to get length of null array"
        case 0x27: return "throw with null exception"
        case 0x1d: return "Attempt to lock a null object"
        case 0x1e: return "Attempt to unlock a null object"
        default: return nil
        }
    }

    // MARK: - とても短いメソッド

    /// m がとても短いメソッドか調べて trivKind などを書く（1 回だけ）
    @inline(never)
    func classifyTrivial(_ m: VMMethod, _ c: DexCode) {
        m.trivKind = 1
        guard let dex = m.dex, c.tries.isEmpty, m.access & 0x20020 == 0 else { return }
        let ins = c.insns
        let thisReg = c.registersSize - c.insSize
        let isStatic = m.isStatic
        @inline(__always) func op(_ i: Int) -> UInt8 { UInt8(truncatingIfNeeded: ins[i]) }
        @inline(__always) func a4(_ i: Int) -> Int { Int((ins[i] >> 8) & 0xf) }
        @inline(__always) func b4(_ i: Int) -> Int { Int(ins[i] >> 12) }
        @inline(__always) func a8(_ i: Int) -> Int { Int(ins[i] >> 8) }
        func field(_ idx: Int) -> VMField? {
            let dc: DexCache
            if let x = m.dcache { dc = x } else { dc = cache(dex); m.dcache = dc }
            guard let f = try? resolveField(dc, dex, idx), !f.isStatic else { return nil }
            return f
        }
        if ins.count == 1 && op(0) == 0x0e {
            m.trivKind = 5
        } else if ins.count == 3, !isStatic, (0x52...0x58).contains(op(0)), b4(0) == thisReg {
            // iget vA, this, f ; return vA（型が合うものだけ）
            let o = op(0), r = op(2)
            let ok = (o == 0x54 && r == 0x11) || (o == 0x53 && r == 0x10) || (o != 0x54 && o != 0x53 && r == 0x0f)
            guard ok, a8(2) == a4(0), let f = field(Int(ins[1])) else { return }
            m.trivField = f; m.trivOp = o; m.trivKind = o == 0x54 ? 3 : 2
        } else if ins.count == 3, !isStatic, (0x59...0x5f).contains(op(0)), op(2) == 0x0e, b4(0) == thisReg, a4(0) == thisReg + 1 {
            // iput 引数, this, f ; return-void
            guard let f = field(Int(ins[1])) else { return }
            m.trivField = f; m.trivOp = op(0); m.trivKind = 4
        } else if ins.count == 2 && op(0) == 0x12 && op(1) == 0x0f && a8(1) == a4(0) {
            // const/4 vA, #n ; return vA
            m.trivConst = Int64(Int32(Int16(bitPattern: ins[0]) >> 12)); m.trivKind = 6
        }
    }

    /// とても短いメソッドをその場で済ませる。false なら普通に呼ぶ（受け手が無い時など）
    @inline(__always)
    func trivialCall(_ m: VMMethod, _ recv: VMObject?, _ argReg: Int, _ fp: UnsafeMutablePointer<Int64>, _ fr: UnsafeMutablePointer<VMObject?>) -> Bool {
        m.calls &+= 1
        executed &+= 2
        switch m.trivKind {
        case 5: if !m.isStatic && recv == nil { return false }; return true
        case 6: if !m.isStatic && recv == nil { return false }; retP = m.trivConst; return true
        case 2:
            guard let o = recv, let f = m.trivField else { return false }
            retP = o.fp[f.slot]; return true
        case 3:
            guard let o = recv, let f = m.trivField else { return false }
            retR = o.fr[f.slot]; return true
        case 4:
            guard let o = recv, let f = m.trivField, argReg >= 0 else { return false }
            let v = fp[argReg]
            switch m.trivOp {
            case 0x5b: o.fr[f.slot] = fr[argReg]
            case 0x5a: o.fp[f.slot] = v
            case 0x5c: o.fp[f.slot] = Int64(Int32(truncatingIfNeeded: v) & 1)
            case 0x5d: o.fp[f.slot] = Int64(Int8(truncatingIfNeeded: v))
            case 0x5e: o.fp[f.slot] = Int64(UInt16(truncatingIfNeeded: v))
            case 0x5f: o.fp[f.slot] = Int64(Int16(truncatingIfNeeded: v))
            default: o.fp[f.slot] = Int64(Int32(truncatingIfNeeded: v))
            }
            return true
        default: return false
        }
    }

    // MARK: - 実行

    /// 一定の命令ごとに、鍵を待つスレッドがいれば順番をゆずる（RealThreads.swift）
    @inline(never)
    func checkYield() {
        yieldAt = executed &+ 200_000
        if VMProf.on, depth > 0, let fm = frameBuf[depth &- 1] { VMProf.hit(fm.takeUnretainedValue()) }
        let now = nanoTime()
        if now >= VMStats.nextReport {
            VMStats.nextReport = now &+ 15_000_000_000
            log(RealGfx.memoryLine())
            // dex の中身（まるごと持っているもの。1MB 以上の塊のうち、どれが dex か。使う所だけ読む形は別の行）
            let dx = dexFiles.filter { !$0.data.paged }.map { $0.data.count }.filter { $0 >= 1 << 20 }.sorted(by: >)
            // ほかの大きな持ち物（ファイルの中身・APK・map した範囲）
            var bigs: [(String, Int)] = []
            for (k, v) in vfs.files.data where v.count >= 1 << 20 { bigs.append(("ファイル " + (k.split(separator: "/").last.map(String.init) ?? k), v.count)) }
            for (_, a) in FWNative.apk { if let z = a.zip, z.data.count >= 1 << 20 { bigs.append(("APK " + (a.path.split(separator: "/").last.map(String.init) ?? a.path), z.data.count)) } }
            for r in NativeMem.regions where (r.bytes?.count ?? 0) >= 1 << 20 { bigs.append(("map", r.bytes!.count)) }
            if !bigs.isEmpty { log("[mem] 大きな持ち物: " + bigs.sorted { $0.1 > $1.1 }.prefix(8).map { "\($0.0) \($0.1 >> 20).\((($0.1 & 0xfffff) * 10) >> 20)" }.joined(separator: "・")) }
            if !dx.isEmpty { log("[mem] dex の中身 \(dx.count) 個（合計 \(dx.reduce(0, +) >> 20) MB）: " + dx.map { "\($0 >> 20).\((($0 & 0xfffff) * 10) >> 20)" }.joined(separator: " ")) }
            if DexBytes.reads > 0 { log(DexBytes.statsLine()) }
            if sched != nil { log(threadLine()) }
            if VMProf.on { for l in VMProf.report(40) { log(l) } }
            if JIT.compiled > 0 || JIT.rejected > 0 { log("[jit] 変えた \(JIT.compiled)・変えない \(JIT.rejected)・やめた \(JIT.bailOff)・wasm \(JIT.wasmBytes / 1024) KB・書くのにかかった \(JIT.compileNs / 1_000_000) ms・このスレッドでは見送り \(JIT.deferred) 回") }
            if ArmJit.regions > 0 { log("[jit] .so の領域 \(ArmJit.regions) 個（\(ArmJit.insns) 命令・wasm \(ArmJit.wasmBytes / 1024) KB）・動かした \(ArmJit.runs) 回・途中で出た \(ArmJit.bails) 回・解釈に頼む形 \(ArmJit.helperInsns) 命令（頼んだ \(ArmJit.helperCalls) 回・無い命令 \(ArmJit.helperUndef) 回）") }
        }
        GCReg.maybeCollect(self)
        if sched != nil { gilYield() }
    }

    /// r・p の n 番目の手前まで初めの値を入れる（スレッドのレジスタは使う所だけ触る）
    @inline(__always) func ensureRegs(_ n: Int) { if n > rInit { growRegs(n) } }
    @inline(never) func growRegs(_ n: Int) {
        let want = min(stackSize, max(n &+ 4096, rInit &* 2))
        guard want > rInit else { return }
        (p + rInit).initialize(repeating: 0, count: want - rInit)
        (r + rInit).initialize(repeating: nil, count: want - rInit)
        rInit = want
        curThread?.rInit = want
    }

    func execute(_ m: VMMethod, base: Int) throws {
        if !traceCalls.isEmpty, traceCalls.contains(where: { m.fullName.contains($0) }) { log("[call] " + m.fullName) }
        let code = m.code!
        let dex = m.dex!
        let dc: DexCache
        if let c = m.dcache { dc = c } else { dc = cache(dex); m.dcache = dc }
        let regs = code.registersSize
        m.calls &+= 1
        if executed >= watchNext { try watchCheck() }
        var overflow = base + regs + 512 > stackSize || depth > 2500
        if stackFloor != 0 {
            var mark = 0
            if withUnsafeMutablePointer(to: &mark, { UInt(bitPattern: $0) }) < stackFloor { overflow = true }
        }
        if overflow {
            if traceWarn { log("StackOverflow: " + frames.suffix(12).reversed().map { $0.fullName }.joined(separator: "\n    ← ")) }
            throw try makeThrow("Ljava/lang/StackOverflowError;", nil)
        }
        frameBuf[depth] = Unmanaged.passUnretained(m)
        depth += 1
        defer { depth -= 1 }
        let top = base + regs
        sp = top
        ensureRegs(top &+ 1024)
        // 順番をゆずる・片付け（片付けは Java を呼ぶことがあるので、このメソッドのレジスタの上（sp = top）にしてから）
        if executed >= yieldAt { checkYield() }
        let fp = p + base
        let fr = r + base
        var startPC = 0
        // pc などはこの下の閉じかっこの中に置く（外に置くと、呼び出しのたびに入れ物を作って捨てていた）

        // 速くした（wasm に変えた）メソッドは、まずそちらで動かす（JIT.swift）
        if m.jitState == 1 || (m.jitState == 0 && m.calls >= JIT.threshold && JIT.active) {
            if m.jit == nil { let t0 = nanoTime(); JIT.compile(m); JIT.compileNs &+= nanoTime() &- t0 }
            if let j = m.jit, j.entryOK {
                let rr = try jitRun(m, j, base: base, top: top, block: 0)
                if rr == -1 { return }
                startPC = rr
            }
        }

        // 数の読み書き
        @inline(__always) func gi(_ i: Int) -> Int32 { Int32(truncatingIfNeeded: fp[i]) }
        @inline(__always) func gl(_ i: Int) -> Int64 { fp[i] }
        @inline(__always) func gf(_ i: Int) -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: fp[i])) }
        @inline(__always) func gd(_ i: Int) -> Double { Double(bitPattern: UInt64(bitPattern: fp[i])) }
        @inline(__always) func clr(_ i: Int) { if fr[i] != nil { fr[i] = nil } }
        @inline(__always) func si(_ i: Int, _ v: Int32) { fp[i] = Int64(v); clr(i) }
        @inline(__always) func sl(_ i: Int, _ v: Int64) { fp[i] = v; clr(i) }
        @inline(__always) func sf(_ i: Int, _ v: Float) { fp[i] = Int64(v.bitPattern); clr(i) }
        @inline(__always) func sd(_ i: Int, _ v: Double) { fp[i] = Int64(bitPattern: v.bitPattern); clr(i) }
        @inline(__always) func so(_ i: Int, _ o: VMObject?) { fr[i] = o; fp[i] = o == nil ? 0 : 1 }

        return try code.insns.withUnsafeBufferPointer { ip in
            var pc = startPC
            var exception: VMObject?
            var backs = 0
            // pc は引数で渡す（閉じかっこの中の関数が pc をつかむと、呼び出しのたびに pc の入れ物を作ってしまう）
            func npe(_ at: Int) throws -> JavaThrow { try makeThrow("Ljava/lang/NullPointerException;", npeMessage(dex, ip[at], at + 1 < ip.count ? Int(ip[at + 1]) : 0)) }

            @inline(__always) func obj(_ i: Int) throws -> VMObject {
                guard let o = fr[i] else { throw try npe(pc) }
                return o
            }
            @inline(__always) func arr(_ i: Int, _ idx: Int32) throws -> VMArray {
                guard let o = fr[i] else { throw try npe(pc) }
                let a = unsafeDowncast(o, to: VMArray.self)
                if idx < 0 || Int(idx) >= a.count {
                    throw try makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(a.count); index=\(idx)")
                }
                return a
            }
            func divZero() throws -> JavaThrow { try makeThrow("Ljava/lang/ArithmeticException;", "divide by zero") }

            /// 後ろへ戻る時: 順番をゆずるか見る。ループを何周もしたら wasm に変えて、そこから続ける。true = return した
            @inline(__always) func back() throws -> Bool {
                if executed >= yieldAt { checkYield() }
                backs &+= 1
                if backs & 127 == 0 && m.jitState != 2 && JIT.active {
                    let rr = try osr(pc)
                    if rr == -1 { return true }
                    if rr >= 0 { pc = rr }
                }
                return false
            }
            /// -1 = return した・-2 = そのまま・ほか = 続きの pc
            @inline(never) func osr(_ at: Int) throws -> Int {
                if m.jit == nil { let t0 = nanoTime(); JIT.compile(m); JIT.compileNs &+= nanoTime() &- t0 }
                guard let j = m.jit, j.blockOf[at] >= 0 else { return -2 }
                return try jitRun(m, j, base: base, top: top, block: j.blockOf[at])
            }

            /// 呼び出し。regsList は引数のレジスタ番号（35c）または nil（3rc の時は first・count）
            func doInvoke(at: Int, kind: Int, midx: Int, count: Int, first: Int, list: (Int, Int, Int, Int, Int)) throws {
                let ref = try resolveMethod(dc, dex, midx)
                var target = ref
                @inline(__always) func reg(_ k: Int) -> Int {
                    if first >= 0 { return first + k }
                    switch k {
                    case 0: return list.0
                    case 1: return list.1
                    case 2: return list.2
                    case 3: return list.3
                    default: return list.4
                    }
                }
                switch kind {
                case 0: // virtual
                    guard let recv = fr[reg(0)] else { throw try npe(at) }
                    // 抽象クラスから、インターフェースにしか書かれていないメソッドを呼ぶこともある（その時は名前で探す）
                    if ref.vtableIndex >= 0 && ref.vtableIndex < recv.cls.vtable.count && !ref.owner.isInterface {
                        target = recv.cls.vtable[ref.vtableIndex]
                    } else if let t = recv.cls.findVirtual(ref.key) {
                        target = t
                    }
                case 1: // super
                    if ref.owner.isInterface {
                        target = ref
                    } else if let s = m.owner.superClass, let t = s.findVirtual(ref.key) {
                        target = t
                    }
                case 2: // direct
                    if fr[reg(0)] == nil { throw try npe(at) }
                case 3: // static
                    try ensureInit(ref.owner)
                default: // interface
                    guard let recv = fr[reg(0)] else { throw try npe(at) }
                    guard let t = recv.cls.findVirtual(ref.key) else {
                        if sysDefault(recv.cls, ref.key) { sp = top; return }
                        throw try makeThrow("Ljava/lang/AbstractMethodError;", "\(recv.cls.name)->\(ref.key)")
                    }
                    target = t
                }
                if let c = target.code {
                    if target.trivKind != 1 && traceCalls.isEmpty {
                        if target.trivKind == 0 { classifyTrivial(target, c) }
                        if target.trivKind != 1 && trivialCall(target, kind == 3 ? nil : fr[reg(0)], count > 1 ? reg(1) : -1, fp, fr) { sp = top; return }
                    }
                    let dst = top + c.registersSize - c.insSize
                    ensureRegs(top &+ c.registersSize &+ 64)
                    for k in 0..<count {
                        let s = reg(k)
                        p[dst + k] = fp[s]
                        r[dst + k] = fr[s]
                    }
                    try execute(target, base: top)
                } else if let n = target.native {
                    for k in 0..<count {
                        let s = reg(k)
                        p[top + k] = fp[s]
                        r[top + k] = fr[s]
                    }
                    sp = top + count
                    try n(self, top)
                } else {
                    if kind != 3, let recv = fr[reg(0)], sysDefault(recv.cls, target.key) { sp = top; return }
                    throw try makeThrow("Ljava/lang/AbstractMethodError;", target.fullName)
                }
                sp = top
            }

            while true {
                do {
                    while true {
                        let ins = ip[pc]
                        let op = UInt8(truncatingIfNeeded: ins)
                        let a8 = Int(ins >> 8)
                        let a4 = Int((ins >> 8) & 0xf)
                        let b4 = Int(ins >> 12)
                        executed &+= 1

                        switch op {
                        case 0x00: // nop（データの塊はここに来ない）
                            pc += 1
                        case 0x01: sl(a4, fp[b4]); pc += 1                              // move
                        case 0x02: sl(a8, fp[Int(ip[pc + 1])]); pc += 2                  // move/from16
                        case 0x03: sl(Int(ip[pc + 1]), fp[Int(ip[pc + 2])]); pc += 3     // move/16
                        case 0x04: sl(a4, fp[b4]); pc += 1                              // move-wide
                        case 0x05: sl(a8, fp[Int(ip[pc + 1])]); pc += 2
                        case 0x06: sl(Int(ip[pc + 1]), fp[Int(ip[pc + 2])]); pc += 3
                        case 0x07: so(a4, fr[b4]); pc += 1                              // move-object
                        case 0x08: so(a8, fr[Int(ip[pc + 1])]); pc += 2
                        case 0x09: so(Int(ip[pc + 1]), fr[Int(ip[pc + 2])]); pc += 3
                        case 0x0a, 0x0b: sl(a8, retP); pc += 1                          // move-result(-wide)
                        case 0x0c: so(a8, retR); retR = nil; pc += 1                    // move-result-object
                        case 0x0d: so(a8, exception); exception = nil; pc += 1          // move-exception
                        case 0x0e: return                                               // return-void
                        case 0x0f, 0x10: retP = fp[a8]; return                          // return(-wide)
                        case 0x11: retR = fr[a8]; return                                // return-object
                        case 0x12: si(a4, Int32(Int16(bitPattern: ins) >> 12)); pc += 1 // const/4
                        case 0x13: si(a8, Int32(Int16(bitPattern: ip[pc + 1]))); pc += 2 // const/16
                        case 0x14: si(a8, Int32(bitPattern: UInt32(ip[pc + 1]) | UInt32(ip[pc + 2]) << 16)); pc += 3
                        case 0x15: si(a8, Int32(bitPattern: UInt32(ip[pc + 1]) << 16)); pc += 2 // const/high16
                        case 0x16: sl(a8, Int64(Int16(bitPattern: ip[pc + 1]))); pc += 2
                        case 0x17: sl(a8, Int64(Int32(bitPattern: UInt32(ip[pc + 1]) | UInt32(ip[pc + 2]) << 16))); pc += 3
                        case 0x18:
                            var v: UInt64 = 0
                            for k in 0..<4 { v |= UInt64(ip[pc + 1 + k]) << (16 * UInt64(k)) }
                            sl(a8, Int64(bitPattern: v)); pc += 5
                        case 0x19: sl(a8, Int64(Int16(bitPattern: ip[pc + 1])) << 48); pc += 2
                        case 0x1a: so(a8, resolveString(dc, dex, Int(ip[pc + 1]))); pc += 2   // const-string
                        case 0x1b: so(a8, resolveString(dc, dex, Int(ip[pc + 1]) | Int(ip[pc + 2]) << 16)); pc += 3
                        case 0x1c: so(a8, try classObject(resolveClass(dc, dex, Int(ip[pc + 1])))); pc += 2 // const-class
                        case 0x1d: // monitor-enter
                            let o = try obj(a8)
                            if sched != nil { try monitorEnter(o) }
                            pc += 1
                        case 0x1e: // monitor-exit
                            let o = try obj(a8)
                            pc += 1
                            if sched != nil { try monitorExit(o) }
                        case 0x1f: // check-cast
                            if let o = fr[a8] {
                                let c = try resolveClass(dc, dex, Int(ip[pc + 1]))
                                if !o.cls.isSubclass(of: c) {
                                    throw try makeThrow("Ljava/lang/ClassCastException;", "\(o.cls.javaName) cannot be cast to \(c.javaName)")
                                }
                            }
                            pc += 2
                        case 0x20: // instance-of
                            var res: Int32 = 0
                            if let o = fr[b4] {
                                let c = try resolveClass(dc, dex, Int(ip[pc + 1]))
                                res = o.cls.isSubclass(of: c) ? 1 : 0
                            }
                            si(a4, res); pc += 2
                        case 0x21: // array-length
                            guard let o = fr[b4] else { throw try npe(pc) }
                            si(a4, Int32(unsafeDowncast(o, to: VMArray.self).count)); pc += 1
                        case 0x22: // new-instance
                            let c = try resolveClass(dc, dex, Int(ip[pc + 1]))
                            try ensureInit(c)
                            so(a8, newObject(c)); pc += 2
                        case 0x23: // new-array
                            let n = gi(b4)
                            if n < 0 { throw try makeThrow("Ljava/lang/NegativeArraySizeException;", "\(n)") }
                            so(a4, newArray(try resolveClass(dc, dex, Int(ip[pc + 1])), Int(n))); pc += 2
                        case 0x24, 0x25: // filled-new-array(/range)
                            let c = try resolveClass(dc, dex, Int(ip[pc + 1]))
                            let w = Int(ip[pc + 2])
                            let n = op == 0x24 ? b4 : a8
                            let a = newArray(c, n)
                            for k in 0..<n {
                                let reg: Int
                                if op == 0x25 { reg = w + k } else {
                                    switch k {
                                    case 0: reg = w & 0xf
                                    case 1: reg = (w >> 4) & 0xf
                                    case 2: reg = (w >> 8) & 0xf
                                    case 3: reg = (w >> 12) & 0xf
                                    default: reg = a4
                                    }
                                }
                                if a.isRef { a.r[k] = fr[reg] } else { a.p[k] = fp[reg] }
                            }
                            retR = a; pc += 3
                        case 0x26: // fill-array-data
                            let off = Int(Int32(bitPattern: UInt32(ip[pc + 1]) | UInt32(ip[pc + 2]) << 16))
                            let t = pc + off
                            let width = Int(ip[t + 1])
                            let n = Int(ip[t + 2]) | Int(ip[t + 3]) << 16
                            let a = unsafeDowncast(try obj(a8), to: VMArray.self)
                            if n > a.count {
                                throw try makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(a.count); index=\(n)")
                            }
                            for k in 0..<n {
                                var v: UInt64 = 0
                                for b in 0..<width {
                                    let byteIndex = k * width + b
                                    let word = ip[t + 4 + byteIndex / 2]
                                    let byte = (byteIndex & 1) == 0 ? word & 0xff : word >> 8
                                    v |= UInt64(byte) << (8 * UInt64(b))
                                }
                                a.p[k] = storeArrayValue(a.elem, v, width)
                            }
                            pc += 3
                        case 0x27: // throw
                            throw JavaThrow(obj: try obj(a8))
                        case 0x28: // goto（後ろへ戻る時は、ほかのスレッドに順番をゆずるか見る）
                            let off = Int(Int8(truncatingIfNeeded: a8)); pc += off
                            if off <= 0, try back() { return }
                        case 0x29: // goto/16
                            let off = Int(Int16(bitPattern: ip[pc + 1])); pc += off
                            if off <= 0, try back() { return }
                        case 0x2a:
                            let off = Int(Int32(bitPattern: UInt32(ip[pc + 1]) | UInt32(ip[pc + 2]) << 16)); pc += off
                            if off <= 0, try back() { return }
                        case 0x2b: // packed-switch
                            let t = pc + Int(Int32(bitPattern: UInt32(ip[pc + 1]) | UInt32(ip[pc + 2]) << 16))
                            let size = Int(ip[t + 1])
                            let firstKey = Int32(bitPattern: UInt32(ip[t + 2]) | UInt32(ip[t + 3]) << 16)
                            let v = gi(a8)
                            let k = Int(v) - Int(firstKey)
                            if k >= 0 && k < size {
                                let o = t + 4 + k * 2
                                pc += Int(Int32(bitPattern: UInt32(ip[o]) | UInt32(ip[o + 1]) << 16))
                            } else { pc += 3 }
                        case 0x2c: // sparse-switch
                            let t = pc + Int(Int32(bitPattern: UInt32(ip[pc + 1]) | UInt32(ip[pc + 2]) << 16))
                            let size = Int(ip[t + 1])
                            let v = gi(a8)
                            var jumped = false
                            for k in 0..<size {
                                let o = t + 2 + k * 2
                                let key = Int32(bitPattern: UInt32(ip[o]) | UInt32(ip[o + 1]) << 16)
                                if key == v {
                                    let to = t + 2 + size * 2 + k * 2
                                    pc += Int(Int32(bitPattern: UInt32(ip[to]) | UInt32(ip[to + 1]) << 16))
                                    jumped = true; break
                                }
                                if key > v { break }
                            }
                            if !jumped { pc += 3 }
                        case 0x2d...0x31: // cmp
                            let w = ip[pc + 1]
                            let b = Int(w & 0xff), c = Int(w >> 8)
                            var res: Int32
                            switch op {
                            case 0x2d, 0x2e:
                                let x = gf(b), y = gf(c)
                                if x.isNaN || y.isNaN { res = op == 0x2d ? -1 : 1 } else { res = x < y ? -1 : (x == y ? 0 : 1) }
                            case 0x2f, 0x30:
                                let x = gd(b), y = gd(c)
                                if x.isNaN || y.isNaN { res = op == 0x2f ? -1 : 1 } else { res = x < y ? -1 : (x == y ? 0 : 1) }
                            default:
                                let x = gl(b), y = gl(c)
                                res = x < y ? -1 : (x == y ? 0 : 1)
                            }
                            si(a8, res); pc += 2
                        case 0x32...0x37: // if-eq など（2 つを比べる）
                            let take: Bool
                            switch op {
                            case 0x32: take = fp[a4] == fp[b4] && fr[a4] === fr[b4]
                            case 0x33: take = !(fp[a4] == fp[b4] && fr[a4] === fr[b4])
                            case 0x34: take = gi(a4) < gi(b4)
                            case 0x35: take = gi(a4) >= gi(b4)
                            case 0x36: take = gi(a4) > gi(b4)
                            default: take = gi(a4) <= gi(b4)
                            }
                            if take { let off = Int(Int16(bitPattern: ip[pc + 1])); pc += off; if off <= 0, try back() { return } } else { pc += 2 }
                        case 0x38...0x3d: // if-eqz など（0 と比べる）
                            let v = gi(a8)
                            let take: Bool
                            switch op {
                            case 0x38: take = v == 0
                            case 0x39: take = v != 0
                            case 0x3a: take = v < 0
                            case 0x3b: take = v >= 0
                            case 0x3c: take = v > 0
                            default: take = v <= 0
                            }
                            if take { let off = Int(Int16(bitPattern: ip[pc + 1])); pc += off; if off <= 0, try back() { return } } else { pc += 2 }
                        case 0x44...0x51: // aget / aput
                            let w = ip[pc + 1]
                            let b = Int(w & 0xff), c = Int(w >> 8)
                            let a = try arr(b, gi(c))
                            let i = Int(gi(c))
                            switch op {
                            case 0x44, 0x45, 0x47, 0x48, 0x49, 0x4a: sl(a8, a.p[i])
                            case 0x46: so(a8, a.r[i])
                            case 0x4b: a.p[i] = Int64(gi(a8))                                     // aput
                            case 0x4c: a.p[i] = gl(a8)                                            // aput-wide
                            case 0x4d: // aput-object
                                if let o = fr[a8], let ct = a.cls.componentType, !o.cls.isSubclass(of: ct) {
                                    throw try makeThrow("Ljava/lang/ArrayStoreException;", o.cls.javaName)
                                }
                                a.r[i] = fr[a8]
                            case 0x4e: a.p[i] = Int64(gi(a8) & 1)
                            case 0x4f: a.p[i] = Int64(Int8(truncatingIfNeeded: gi(a8)))
                            case 0x50: a.p[i] = Int64(UInt16(truncatingIfNeeded: gi(a8)))
                            default: a.p[i] = Int64(Int16(truncatingIfNeeded: gi(a8)))
                            }
                            pc += 2
                        case 0x52...0x5f: // iget / iput
                            let f = try resolveField(dc, dex, Int(ip[pc + 1]))
                            let o = try obj(b4)
                            switch op {
                            case 0x52, 0x53, 0x55, 0x56, 0x57, 0x58: sl(a4, o.fp[f.slot])
                            case 0x54: so(a4, o.fr[f.slot])
                            case 0x5b: o.fr[f.slot] = fr[a4]
                            case 0x5a: o.fp[f.slot] = fp[a4]
                            case 0x5c: o.fp[f.slot] = Int64(gi(a4) & 1)
                            case 0x5d: o.fp[f.slot] = Int64(Int8(truncatingIfNeeded: gi(a4)))
                            case 0x5e: o.fp[f.slot] = Int64(UInt16(truncatingIfNeeded: gi(a4)))
                            case 0x5f: o.fp[f.slot] = Int64(Int16(truncatingIfNeeded: gi(a4)))
                            default: o.fp[f.slot] = Int64(gi(a4))
                            }
                            pc += 2
                        case 0x60...0x6d: // sget / sput
                            let f = try resolveField(dc, dex, Int(ip[pc + 1]))
                            let c = f.owner
                            try ensureInit(c)
                            switch op {
                            case 0x60, 0x61, 0x63, 0x64, 0x65, 0x66: sl(a8, c.sp[f.slot])
                            case 0x62: so(a8, c.sr[f.slot])
                            case 0x69: c.sr[f.slot] = fr[a8]
                            case 0x68: c.sp[f.slot] = fp[a8]
                            case 0x6a: c.sp[f.slot] = Int64(gi(a8) & 1)
                            case 0x6b: c.sp[f.slot] = Int64(Int8(truncatingIfNeeded: gi(a8)))
                            case 0x6c: c.sp[f.slot] = Int64(UInt16(truncatingIfNeeded: gi(a8)))
                            case 0x6d: c.sp[f.slot] = Int64(Int16(truncatingIfNeeded: gi(a8)))
                            default: c.sp[f.slot] = Int64(gi(a8))
                            }
                            pc += 2
                        case 0x6e...0x72: // invoke-*
                            let w = Int(ip[pc + 2])
                            try doInvoke(at: pc, kind: Int(op) - 0x6e, midx: Int(ip[pc + 1]), count: b4, first: -1,
                                         list: (w & 0xf, (w >> 4) & 0xf, (w >> 8) & 0xf, (w >> 12) & 0xf, a4))
                            pc += 3
                        case 0x74...0x78: // invoke-*/range
                            try doInvoke(at: pc, kind: Int(op) - 0x74, midx: Int(ip[pc + 1]), count: a8, first: Int(ip[pc + 2]),
                                         list: (0, 0, 0, 0, 0))
                            pc += 3
                        case 0xfa, 0xfb: // invoke-polymorphic（VarHandle・MethodHandle）
                            let midx = Int(ip[pc + 1])
                            var rl: [Int]
                            if op == 0xfa {
                                let w = Int(ip[pc + 2])
                                rl = Array([w & 0xf, (w >> 4) & 0xf, (w >> 8) & 0xf, (w >> 12) & 0xf, a4].prefix(b4))
                            } else {
                                let f0 = Int(ip[pc + 2]); rl = (0..<a8).map { f0 + $0 }
                            }
                            try invokePolymorphic(cls: dex.methodClass(midx), name: dex.methodName(midx),
                                                  proto: dex.protoDescriptors[Int(ip[pc + 3])], regs: rl.map { (fp[$0], fr[$0]) })
                            sp = top
                            pc += 4
                        case 0x7b...0x8f: // 1 つの値の計算・型の変換
                            switch op {
                            case 0x7b: si(a4, 0 &- gi(b4))
                            case 0x7c: si(a4, ~gi(b4))
                            case 0x7d: sl(a4, 0 &- gl(b4))
                            case 0x7e: sl(a4, ~gl(b4))
                            case 0x7f: sf(a4, -gf(b4))
                            case 0x80: sd(a4, -gd(b4))
                            case 0x81: sl(a4, Int64(gi(b4)))
                            case 0x82: sf(a4, Float(gi(b4)))
                            case 0x83: sd(a4, Double(gi(b4)))
                            case 0x84: si(a4, Int32(truncatingIfNeeded: gl(b4)))
                            case 0x85: sf(a4, Float(gl(b4)))
                            case 0x86: sd(a4, Double(gl(b4)))
                            case 0x87: si(a4, f2i(Double(gf(b4))))
                            case 0x88: sl(a4, f2l(Double(gf(b4))))
                            case 0x89: sd(a4, Double(gf(b4)))
                            case 0x8a: si(a4, f2i(gd(b4)))
                            case 0x8b: sl(a4, f2l(gd(b4)))
                            case 0x8c: sf(a4, Float(gd(b4)))
                            case 0x8d: si(a4, Int32(Int8(truncatingIfNeeded: gi(b4))))
                            case 0x8e: si(a4, Int32(UInt16(truncatingIfNeeded: gi(b4))))
                            default: si(a4, Int32(Int16(truncatingIfNeeded: gi(b4))))
                            }
                            pc += 1
                        case 0x90...0xaf: // 2 つの値の計算（vAA = vBB op vCC）
                            let w = ip[pc + 1]
                            try binop(op - 0x90, a8, Int(w & 0xff), Int(w >> 8))
                            pc += 2
                        case 0xb0...0xcf: // 2addr（vA = vA op vB）
                            try binop(op - 0xb0, a4, a4, b4)
                            pc += 1
                        case 0xd0...0xd7: // lit16
                            let lit = Int32(Int16(bitPattern: ip[pc + 1]))
                            try litop(Int(op - 0xd0), a4, gi(b4), lit)
                            pc += 2
                        case 0xd8...0xe2: // lit8
                            let w = ip[pc + 1]
                            let lit = Int32(Int8(truncatingIfNeeded: w >> 8))
                            try litop(Int(op - 0xd8), a8, gi(Int(w & 0xff)), lit)
                            pc += 2
                        default:
                            throw VMFatal(description: "未対応の命令 0x\(String(op, radix: 16))（\(m.fullName) の \(pc) 番目）")
                        }
                    }
                } catch let t as JavaThrow {
                    guard let h = findHandler(code, dc, dex, pc: pc, exc: t.obj) else { throw t }
                    sp = top
                    exception = t.obj
                    pc = h
                }
            }

            // MARK: 計算

            func binop(_ k: UInt8, _ d: Int, _ b: Int, _ c: Int) throws {
                switch k {
                // int
                case 0x00: si(d, gi(b) &+ gi(c))
                case 0x01: si(d, gi(b) &- gi(c))
                case 0x02: si(d, gi(b) &* gi(c))
                case 0x03: let y = gi(c); if y == 0 { throw try divZero() }; si(d, gi(b).dividedReportingOverflow(by: y).partialValue)
                case 0x04: let y = gi(c); if y == 0 { throw try divZero() }; si(d, gi(b).remainderReportingOverflow(dividingBy: y).partialValue)
                case 0x05: si(d, gi(b) & gi(c))
                case 0x06: si(d, gi(b) | gi(c))
                case 0x07: si(d, gi(b) ^ gi(c))
                case 0x08: si(d, gi(b) << (gi(c) & 31))
                case 0x09: si(d, gi(b) >> (gi(c) & 31))
                case 0x0a: si(d, Int32(bitPattern: UInt32(bitPattern: gi(b)) >> UInt32(gi(c) & 31)))
                // long（シフトの右側は int）
                case 0x0b: sl(d, gl(b) &+ gl(c))
                case 0x0c: sl(d, gl(b) &- gl(c))
                case 0x0d: sl(d, gl(b) &* gl(c))
                case 0x0e: let y = gl(c); if y == 0 { throw try divZero() }; sl(d, gl(b).dividedReportingOverflow(by: y).partialValue)
                case 0x0f: let y = gl(c); if y == 0 { throw try divZero() }; sl(d, gl(b).remainderReportingOverflow(dividingBy: y).partialValue)
                case 0x10: sl(d, gl(b) & gl(c))
                case 0x11: sl(d, gl(b) | gl(c))
                case 0x12: sl(d, gl(b) ^ gl(c))
                case 0x13: sl(d, gl(b) << Int64(gi(c) & 63))
                case 0x14: sl(d, gl(b) >> Int64(gi(c) & 63))
                case 0x15: sl(d, Int64(bitPattern: UInt64(bitPattern: gl(b)) >> UInt64(gi(c) & 63)))
                // float
                case 0x16: sf(d, gf(b) + gf(c))
                case 0x17: sf(d, gf(b) - gf(c))
                case 0x18: sf(d, gf(b) * gf(c))
                case 0x19: sf(d, gf(b) / gf(c))
                case 0x1a: sf(d, gf(b).truncatingRemainder(dividingBy: gf(c)))
                // double
                case 0x1b: sd(d, gd(b) + gd(c))
                case 0x1c: sd(d, gd(b) - gd(c))
                case 0x1d: sd(d, gd(b) * gd(c))
                case 0x1e: sd(d, gd(b) / gd(c))
                default: sd(d, gd(b).truncatingRemainder(dividingBy: gd(c)))
                }
            }

            func litop(_ k: Int, _ d: Int, _ x: Int32, _ lit: Int32) throws {
                switch k {
                case 0: si(d, x &+ lit)
                case 1: si(d, lit &- x)   // rsub
                case 2: si(d, x &* lit)
                case 3: if lit == 0 { throw try divZero() }; si(d, x.dividedReportingOverflow(by: lit).partialValue)
                case 4: if lit == 0 { throw try divZero() }; si(d, x.remainderReportingOverflow(dividingBy: lit).partialValue)
                case 5: si(d, x & lit)
                case 6: si(d, x | lit)
                case 7: si(d, x ^ lit)
                case 8: si(d, x << (lit & 31))
                case 9: si(d, x >> (lit & 31))
                default: si(d, Int32(bitPattern: UInt32(bitPattern: x) >> UInt32(lit & 31)))
                }
            }
        }
    }
}

// MARK: - 小さな道具

/// fill-array-data の値を、配列の型に合わせて Int64 にする
@inline(__always)
func storeArrayValue(_ elem: UInt8, _ v: UInt64, _ width: Int) -> Int64 {
    switch elem {
    case UInt8(ascii: "B"): return Int64(Int8(truncatingIfNeeded: v))
    case UInt8(ascii: "S"): return Int64(Int16(truncatingIfNeeded: v))
    case UInt8(ascii: "I"): return Int64(Int32(truncatingIfNeeded: v))
    default: return Int64(bitPattern: v)   // Z・C・F（ビットのまま）・J・D
    }
}

/// Java の float/double → int（NaN は 0、はみ出たら端に）
@inline(__always)
func f2i(_ x: Double) -> Int32 {
    if x.isNaN { return 0 }
    if x >= 2147483647.0 { return Int32.max }
    if x <= -2147483648.0 { return Int32.min }
    return Int32(x)
}

@inline(__always)
func f2l(_ x: Double) -> Int64 {
    if x.isNaN { return 0 }
    if x >= 9223372036854775807.0 { return Int64.max }
    if x <= -9223372036854775808.0 { return Int64.min }
    return Int64(x)
}
