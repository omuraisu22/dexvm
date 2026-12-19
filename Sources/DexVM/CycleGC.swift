// CycleGC.swift — 参照が輪になって残ったオブジェクトを片付ける（Swift の数え方式 ARC では輪は消えない）
//
// やり方（CPython の GC と同じ「試しに引く」方式）:
//   1. 生きている Java のオブジェクトを全部 GCReg に覚えておく（作った時に入れ、消えた時に出す）
//   2. それぞれの Swift の参照の数を読む
//   3. Java のオブジェクトどうしの参照（フィールド fr・配列 r）の分を引く。残りが 0 より大きければ、
//      Java の外（レジスタ・static・native の表・Swift の変数など）から持たれている = 根
//   4. 根からたどれるものは生きている。たどれないもの（輪になって残ったゴミ）のフィールドを空にすると、ARC が消す
// 外から持たれているかは Swift の参照の数で決めるので、Swift のどこかが持っていれば必ず残る（安全側）。
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif
import CThreads

public enum GCReg {
    nonisolated(unsafe) static var slots = ContiguousArray<UnsafeMutableRawPointer?>()
    nonisolated(unsafe) static var freeSlots = ContiguousArray<Int32>()
    nonisolated(unsafe) public static var nextAt = 300_000
    nonisolated(unsafe) public static var minAt = 300_000
    nonisolated(unsafe) public static var testStep = 0
    nonisolated(unsafe) static var lastRun: Int64 = 0
    nonisolated(unsafe) public static var enabled = true
    nonisolated(unsafe) public static var freedTotal = 0
    nonisolated(unsafe) public static var runs = 0
    // 弱い参照（java.lang.ref.Reference の referent）。本物の Java では、ほかから持たれていなければ消える
    nonisolated(unsafe) static var refKinds: [ObjectIdentifier: UInt8] = [:]   // 0 ふつう・1 弱い（Weak・Phantom・Cleaner）・2 Soft
    nonisolated(unsafe) static var referentSlot = -1
    nonisolated(unsafe) static var refCls: VMClass?
    nonisolated(unsafe) static var softCls: VMClass?
    nonisolated(unsafe) static var cleanerCls: VMClass?
    nonisolated(unsafe) public static var clearedTotal = 0
    nonisolated(unsafe) static var running = false
    nonisolated(unsafe) public static var debug = false
    /// 前回の片付けのあとの malloc の使用中（バイト）。ここから大きく増えたら、物の数が少なくても片付ける
    nonisolated(unsafe) static var bytesAfter: Int64 = 0
    #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
    nonisolated(unsafe) static var mutex: pthread_mutex_t = {
        var m = pthread_mutex_t(); var a = pthread_mutexattr_t()
        pthread_mutexattr_init(&a); pthread_mutexattr_settype(&a, Int32(PTHREAD_MUTEX_RECURSIVE))
        pthread_mutex_init(&m, &a); return m
    }()
    @inline(__always) static func lock() { pthread_mutex_lock(&mutex) }
    @inline(__always) static func unlock() { pthread_mutex_unlock(&mutex) }
    #else
    @inline(__always) static func lock() {}
    @inline(__always) static func unlock() {}
    #endif

    @inline(__always) static func add(_ o: VMObject) -> Int32 {
        let p = Unmanaged.passUnretained(o).toOpaque()
        lock(); defer { unlock() }
        if let i = freeSlots.popLast() { slots[Int(i)] = p; return i }
        slots.append(p); return Int32(slots.count - 1)
    }
    @inline(__always) static func remove(_ i: Int32) {
        guard i >= 0 else { return }
        lock(); slots[Int(i)] = nil; freeSlots.append(i); unlock()
    }

    /// Swift の参照の数（読むための一時的な参照の分を、最初に測ってずらす）
    @inline(never) static func rawCount(_ p: UnsafeMutableRawPointer) -> Int {
        Int(_getRetainCount(Unmanaged<VMObject>.fromOpaque(p).takeUnretainedValue()))
    }
    nonisolated(unsafe) static var bias: Int = -1
    static func calibrate(_ cls: VMClass) {
        let probe = VMObject(cls: cls)   // ここの 1 つだけが持っている
        let p = Unmanaged.passUnretained(probe).toOpaque()
        bias = rawCount(p) - 1
        withExtendedLifetime(probe) {}
    }

    static func setupRefs(_ vm: VM) {
        guard refCls == nil, let rc = vm.classes["Ljava/lang/ref/Reference;"], let f = rc.findField("referent"), !f.isStatic else { return }
        refCls = rc; referentSlot = f.slot
        softCls = vm.classes["Ljava/lang/ref/SoftReference;"]
        cleanerCls = vm.classes["Lsun/misc/Cleaner;"]
    }
    @inline(__always) static func kindOf(_ c: VMClass) -> UInt8 {
        let k = ObjectIdentifier(c)
        if let v = refKinds[k] { return v }
        var v: UInt8 = 0
        if let rc = refCls, c.isSubclass(of: rc) {
            v = 1
            if let sc = softCls, c.isSubclass(of: sc) { v = 2 }
        }
        refKinds[k] = v
        return v
    }

    /// Java の参照（フィールドと配列の中身）を順に渡す。同じ中身を 2 つが共有していたら 1 回だけ
    @inline(__always) static func eachRef(_ o: VMObject, _ seen: inout Set<UnsafeRawPointer>, _ f: (VMObject) -> Void) {
        if !o.fr.isEmpty {
            let b = o.fr.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress!) }
            if seen.insert(b).inserted { for case let c? in o.fr { f(c) } }
        }
        if let a = o as? VMArray, a.isRef, !a.r.isEmpty {
            let b = a.r.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress!) }
            if seen.insert(b).inserted { for case let c? in a.r { f(c) } }
        }
    }

    /// 輪のゴミを片付ける。片付けた数を返す（-1 = 数えるのが合わず、何もしなかった）
    nonisolated(unsafe) static var pendingRefs: [VMObject] = []
    static func collect(_ vm: VM, softWeak: Bool = false) -> Int {
        guard enabled, bias >= 0 else { return 0 }
        lock(); defer { unlock() }
        VM.crumb("GC（\(runs + 1) 回目）でオブジェクトの参照を数えている途中・スレッド \(vm.curThread?.id ?? 0)")
        defer { VM.crumb("GC（\(runs + 1) 回目）が終わったところ") }
        let n = slots.count
        var refs = [Int32](repeating: Int32.min, count: n)
        for i in 0..<n { if let p = slots[i] { refs[i] = Int32(truncatingIfNeeded: rawCount(p) - bias) } }
        // Java のオブジェクトどうしの参照の分を引く
        var seen = Set<UnsafeRawPointer>()
        for i in 0..<n where refs[i] != Int32.min {
            let o = Unmanaged<VMObject>.fromOpaque(slots[i]!).takeUnretainedValue()
            eachRef(o, &seen) { c in let k = Int(c.gcSlot); if k >= 0 && k < n && refs[k] != Int32.min { refs[k] -= 1 } }
        }
        // 外から持たれているもの（根）からたどる
        var alive = [Bool](repeating: false, count: n)
        var work: [Int] = []
        for i in 0..<n where refs[i] != Int32.min {
            if refs[i] < 0 { vm.log("[gc] 参照の数が合わないので片付けをやめました"); enabled = false; return -1 }
            if refs[i] > 0 { alive[i] = true; work.append(i) }
        }
        seen.removeAll(keepingCapacity: true)
        // 弱い参照の先はたどらない（Soft は、メモリが多い時だけ弱い扱い）
        let rs = referentSlot
        var weakRefs: [Int] = []
        while let i = work.popLast() {
            let o = Unmanaged<VMObject>.fromOpaque(slots[i]!).takeUnretainedValue()
            let kind = rs >= 0 && rs < o.fr.count ? kindOf(o.cls) : 0
            if kind == 1 || (kind == 2 && softWeak) {
                weakRefs.append(i)
                for (j, c) in o.fr.enumerated() where j != rs {
                    if let c = c { let k = Int(c.gcSlot); if k >= 0 && k < n && !alive[k] && refs[k] != Int32.min { alive[k] = true; work.append(k) } }
                }
                continue
            }
            eachRef(o, &seen) { c in let k = Int(c.gcSlot); if k >= 0 && k < n && !alive[k] && refs[k] != Int32.min { alive[k] = true; work.append(k) } }
        }
        // 先が消える弱い参照（空にするのは、消えるものを全部つかんだあと）
        var toClear: [VMObject] = []
        for i in weakRefs {
            let o = Unmanaged<VMObject>.fromOpaque(slots[i]!).takeUnretainedValue()
            guard let t = o.fr[rs] else { continue }
            let k = Int(t.gcSlot)
            if k >= 0 && k < n && refs[k] != Int32.min && !alive[k] { toClear.append(o) }
        }
        // たどれなかったもの = 輪になって残ったゴミ。いったん全部つかんでから、参照を切る
        var garbage: [VMObject] = []
        for i in 0..<n where refs[i] != Int32.min && !alive[i] {
            garbage.append(Unmanaged<VMObject>.fromOpaque(slots[i]!).takeUnretainedValue())
        }
        refs = []; alive = []
        // 弱い参照を空にする（Cleaner と ReferenceQueue のあるものは、あとで知らせる）
        for o in toClear {
            if debug { vm.log("[gc] 弱い参照を空に: \(o.cls.name) → \(o.fr[rs]!.cls.name)") }
            o.fr[rs] = nil; pendingRefs.append(o)
        }
        toClear = []
        for o in garbage {
            for k in o.fr.indices { o.fr[k] = nil }
            if let a = o as? VMArray, a.isRef { for k in a.r.indices { a.r[k] = nil } }
            o.monitor = nil
        }
        let k = garbage.count
        garbage.removeAll()
        // 空いた場所を詰める（多すぎる時だけ。番号は変えない）
        return k
    }

    /// 生きている Java の物を型ごとに数え、使っていそうなバイト数の多い順に top 個（[mem] の行に出す）
    static func histogram(top: Int) -> String {
        lock(); defer { unlock() }
        var by: [ObjectIdentifier: (VMClass, Int, Int)] = [:]
        for case let p? in slots {
            let o = Unmanaged<VMObject>.fromOpaque(p).takeUnretainedValue()
            var b = 48
            if !o.fp.isEmpty { b += 32 + o.fp.capacity * 8 }
            if !o.fr.isEmpty { b += 32 + o.fr.capacity * 8 }
            if let s = o as? VMString { b += 32 + s.chars.capacity * 2 }
            else if let a = o as? VMArray { b += a.isRef ? 32 + a.r.capacity * 8 : a.p.count * a.p.width }
            let k = ObjectIdentifier(o.cls)
            let v = by[k] ?? (o.cls, 0, 0)
            by[k] = (v.0, v.1 + 1, v.2 + b)
        }
        let s = by.values.sorted { $0.2 > $1.2 }.prefix(top)
        return s.map { "\($0.0.name) \($0.1) 個 \($0.2 >> 20) MB" }.joined(separator: "・")
    }

    static func mb(_ b: Int) -> String { let t = (b * 10 + (1 << 19)) >> 20; return "\(t / 10).\(t % 10)" }
    /// String の中身: 文字の数・持っている容量・長い物の先頭
    static func stringLine(top: Int) -> String {
        lock(); defer { unlock() }
        var n = 0, used = 0, cap = 0
        var big: [(Int, Int, VMString)] = []
        var lens = [Int](repeating: 0, count: 6)   // 〜15, 〜255, 〜1K, 〜4K, 〜64K, それ以上
        for case let p? in slots {
            guard let o = Unmanaged<VMObject>.fromOpaque(p).takeUnretainedValue() as? VMString else { continue }
            let c = o.chars.count, k = o.chars.capacity
            n += 1; used += c; cap += k
            lens[c < 16 ? 0 : c < 256 ? 1 : c < 1024 ? 2 : c < 4096 ? 3 : c < 65536 ? 4 : 5] += 1
            if big.count < top || k > big[big.count - 1].1 {
                big.append((c, k, o)); big.sort { $0.1 > $1.1 }
                if big.count > top { big.removeLast() }
            }
        }
        var t = "[mem] String \(n) 個: 文字 \(mb(used * 2)) MB・容量 \(mb(cap * 2)) MB・長さ別 \(lens.map(String.init).joined(separator: "/"))"
        for (c, k, o) in big {
            let head = o.chars.prefix(24).map { $0 >= 0x20 && $0 < 0x7f ? Character(Unicode.Scalar(UInt8($0))) : "." }
            t += "・\(c) 文字（容量 \(k)）\"\(String(head))\""
        }
        return t
    }

    /// checkYield から: オブジェクトが前回の残りの 2 倍（少なくとも 30 万）を超えたか、
    /// malloc の使用中が前回の片付けのあとより 96MB（多い時は 48・32MB）以上増えたら片付ける
    static func maybeCollect(_ vm: VM) {
        guard enabled, !running else { return }
        var live: Int64 = 0
        var byBytes = false
        if VMStats.objects < nextAt {
            // 物の数は少ないが、メモリが増えている（大きな物が残っている）
            guard testStep == 0, VMStats.objects >= 20_000 else { return }
            var m = [Int64](repeating: 0, count: 36)
            m.withUnsafeMutableBufferPointer { dexvm_malloc_stats($0.baseAddress!) }
            live = m[0]
            // 使用中が多いほど、こまめに片付ける（iPad はメモリの上限が近い。wasm のメモリは一度増えると減らないので、増やす前に片付ける）:
            // 160MB 未満 64MB・240MB 未満 32MB・300MB 未満 20MB・それ以上 12MB 増えたら
            // （iPad は 400MB 近くでページを止められる。YouTube の返事の JSON は輪になった Map の山で、片付けないと残る）
            let step: Int64 = live < 160 << 20 ? 64 << 20 : live < 240 << 20 ? 32 << 20 : live < 300 << 20 ? 20 << 20 : 12 << 20
            guard live > 0, live - bytesAfter >= step else { return }
            byBytes = true
        }
        running = true; defer { running = false }
        if bias < 0, let c = try? vm.findClass("Ljava/lang/Object;") { calibrate(c) }
        setupRefs(vm)
        let t0 = vm.nanoTime()
        let before = VMStats.objects
        // Soft の参照は、メモリが多い時（使用中 500MB 以上）だけ消してよいものとする
        if live == 0 {
            var m = [Int64](repeating: 0, count: 36)
            m.withUnsafeMutableBufferPointer { dexvm_malloc_stats($0.baseAddress!) }
            live = m[0]
        }
        let k = collect(vm, softWeak: live >= 500 << 20)
        if k < 0 { return }
        runs += 1; freedTotal += k
        // 空にした弱い参照を知らせる（Cleaner は clean、ReferenceQueue のあるものは enqueue）。Java を動かすので鍵の外で
        let pend = pendingRefs; pendingRefs = []
        clearedTotal += pend.count
        var cleaned = 0
        for r in pend {
            do {
                if let cc = cleanerCls, r.cls.isSubclass(of: cc), let m = r.cls.findVirtual("clean()V") {
                    _ = try vm.invoke(m, args: [.ref(r)]); cleaned += 1
                } else if let qf = r.cls.findField("queue"), r.fr[qf.slot] != nil, let m = r.cls.findVirtual("enqueue()Z") {
                    _ = try vm.invoke(m, args: [.ref(r)])
                }
            } catch {}
        }
        let after = VMStats.objects
        var m = [Int64](repeating: 0, count: 36)
        m.withUnsafeMutableBufferPointer { dexvm_malloc_stats($0.baseAddress!) }
        bytesAfter = m[0]
        // メモリが多い時（240MB 以上）は、物の数が 1.5 倍になったら片付ける（ふだんは 2 倍）
        nextAt = testStep > 0 ? after + testStep : max(minAt, bytesAfter >= 240 << 20 ? after + after / 2 : after * 2)
        vm.log("[gc] 使わなくなったオブジェクトを片付けました\(byBytes ? "（メモリが増えたので）" : ""): \(before) → \(after) 個（\(k) 個の参照を切った・弱い参照 \(pend.count) 個を空に・native の物 \(cleaned) 個を返した、\((vm.nanoTime() - t0) / 1_000_000) ms）")
        if debug { vm.log("[mem] 多い型: " + histogram(top: 6)); vm.log(stringLine(top: 3)) }
    }
}
