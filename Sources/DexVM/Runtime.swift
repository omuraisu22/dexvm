// Runtime.swift — クラス・オブジェクト・配列・文字列と、VM 全体
//
// レジスタの持ち方（あとで JIT を付けるための形）:
//   ・数（int・long・float・double）は VM 全体で 1 本の「数のスタック」p（UnsafeMutablePointer<Int64>）
//   ・オブジェクトは同じ番号の「参照のスタック」r（UnsafeMutablePointer<AnyObject?>）
//   メソッドを呼ぶと、その上にレジスタの場所を積む（base 番目から registersSize 個）。
//   JIT では p を Wasm のメモリに置けば、変換したコードがそのまま読み書きできる。

/// Java の例外（Swift の throw で運ぶ）
/// 長く動き続けた呼び出しを止める（Java の例外ではないので、アプリには捕まらない）
/// Looper の待ち（MessageQueue.nativePollOnce）: やることが無いので、ページ（や dexrun）に戻る。timeoutMillis 後にまた回す（-1 = 知らせが来るまで）
public struct LooperIdle: Error, CustomStringConvertible {
    public var timeoutMillis: Int32
    public var description: String { "Looper は待ちに入りました（\(timeoutMillis) ms）" }
}
/// 裏のスレッドが「ずっと待つ」に入った（スレッドが 1 本なので、そのスレッドはそこで終わりにする。Java には捕まらない）
public struct ThreadBlocked: Error, CustomStringConvertible { public var description: String { "スレッドがずっと待つに入りました" } }
public struct WatchdogStop: Error, CustomStringConvertible { public var description: String { "20 秒を超えたので止めました" } }

public struct JavaThrow: Error {
    public let obj: VMObject
}

/// 「未実装」など、VM の中で起きた致命的な問題
public struct VMFatal: Error, CustomStringConvertible {
    public let description: String
}

/// メモリの手がかり（数えるだけ。ログに 15 秒ごとに出す）
public enum VMStats {
    nonisolated(unsafe) public static var objects = 0
    nonisolated(unsafe) public static var arrayBytes = 0
    nonisolated(unsafe) static var nextReport: Int64 = 0
}

open class VMObject {
    public let cls: VMClass
    /// フィールド（同じ番号で数と参照の両方を持つ。使うのはどちらか片方）
    public var fp: [Int64]
    public var fr: [VMObject?]
    /// synchronized・wait・notify の係（使った時に作る。RealThreads.swift）
    var monitor: VMMonitor?
    /// GCReg の中の場所（CycleGC.swift）
    var gcSlot: Int32 = -1

    public init(cls: VMClass) {
        self.cls = cls
        let n = cls.instanceFieldCount
        fp = n == 0 ? [] : [Int64](repeating: 0, count: n)
        fr = n == 0 ? [] : [VMObject?](repeating: nil, count: n)
        VMStats.objects &+= 1
        gcSlot = GCReg.add(self)
    }
    deinit { VMStats.objects &-= 1; GCReg.remove(gcSlot) }
}

/// java.lang.String（中身は UTF-16）
public final class VMString: VMObject {
    public var chars: [UInt16]
    var hash: Int32 = 0
    var hashed = false
    public init(cls: VMClass, chars: [UInt16]) {
        self.chars = VMString.exact(chars)
        super.init(cls: cls)
    }
    /// StringBuilder の buf などは中身より大きい容量を持つ。String は変わらないので、
    /// 中身ぴったりの配列に写して持つ（そのままだと 1 文字でも 4KB 持ち続けることがある）
    public static var trim = true
    @inline(__always) static func exact(_ a: [UInt16]) -> [UInt16] {
        let n = a.count
        if !trim || a.capacity <= n + 8 { return a }
        return [UInt16](unsafeUninitializedCapacity: n) { b, k in
            a.withUnsafeBufferPointer { s in
                if n > 0 { b.baseAddress!.initialize(from: s.baseAddress!, count: n) }
            }
            k = n
        }
    }
    public var string: String { String(decoding: chars, as: UTF16.self) }

    public var javaHash: Int32 {
        if !hashed {
            var h: Int32 = 0
            for c in chars { h = h &* 31 &+ Int32(c) }
            hash = h; hashed = true
        }
        return hash
    }
}

/// 配列。数の配列は p、オブジェクトの配列は r を使う
/// 基本型の配列の中身。要素を本来の大きさ（byte・boolean は 1、short・char は 2、
/// int・float は 4、long・double は 8 バイト）で持つ。読むときは Int64 に広げて返す
/// （byte・short・int・float は符号付き、boolean・char は符号なし）。
/// Java の配列そのものなので、代入しても中身は共有される（写すときは copy()）。
public final class PrimArray: RandomAccessCollection, MutableCollection, ExpressibleByArrayLiteral {
    public let kind: UInt8      // Z B C S I F J D
    public let width: Int
    public let count: Int
    public let base: UnsafeMutableRawPointer

    @inline(__always) static func widthOf(_ k: UInt8) -> Int {
        switch k {
        case UInt8(ascii: "Z"), UInt8(ascii: "B"): return 1
        case UInt8(ascii: "C"), UInt8(ascii: "S"): return 2
        case UInt8(ascii: "I"), UInt8(ascii: "F"): return 4
        default: return 8
        }
    }
    public init(kind: UInt8, count: Int) {
        self.kind = kind; self.count = count
        width = PrimArray.widthOf(kind)
        let n = Swift.max(count &* width, 8)
        base = UnsafeMutableRawPointer.allocate(byteCount: n, alignment: 8)
        base.initializeMemory(as: UInt8.self, repeating: 0, count: n)
    }
    public convenience init(kind: UInt8, values: [Int64]) {
        self.init(kind: kind, count: values.count)
        for (i, v) in values.enumerated() { self[i] = v }
    }
    public convenience init(arrayLiteral elements: Int64...) { self.init(kind: UInt8(ascii: "J"), values: elements) }
    deinit { base.deallocate() }

    public var startIndex: Int { 0 }
    public var endIndex: Int { count }
    @inline(__always) public func index(after i: Int) -> Int { i + 1 }
    @inline(__always) public func index(before i: Int) -> Int { i - 1 }

    public subscript(i: Int) -> Int64 {
        @inline(__always) get {
            precondition(i >= 0 && i < count, "配列の外")
            switch kind {
            case UInt8(ascii: "B"): return Int64(base.load(fromByteOffset: i, as: Int8.self))
            case UInt8(ascii: "Z"): return Int64(base.load(fromByteOffset: i, as: UInt8.self))
            case UInt8(ascii: "C"): return Int64(base.load(fromByteOffset: i &* 2, as: UInt16.self))
            case UInt8(ascii: "S"): return Int64(base.load(fromByteOffset: i &* 2, as: Int16.self))
            case UInt8(ascii: "I"), UInt8(ascii: "F"): return Int64(base.load(fromByteOffset: i &* 4, as: Int32.self))
            default: return base.load(fromByteOffset: i &* 8, as: Int64.self)
            }
        }
        @inline(__always) set {
            precondition(i >= 0 && i < count, "配列の外")
            switch width {
            case 1: base.storeBytes(of: UInt8(truncatingIfNeeded: newValue), toByteOffset: i, as: UInt8.self)
            case 2: base.storeBytes(of: UInt16(truncatingIfNeeded: newValue), toByteOffset: i &* 2, as: UInt16.self)
            case 4: base.storeBytes(of: UInt32(truncatingIfNeeded: newValue), toByteOffset: i &* 4, as: UInt32.self)
            default: base.storeBytes(of: newValue, toByteOffset: i &* 8, as: Int64.self)
            }
        }
    }
    /// 中身を写した別の配列（clone 用）
    public func copy() -> PrimArray {
        let n = PrimArray(kind: kind, count: count)
        n.base.copyMemory(from: base, byteCount: count &* width)
        return n
    }
    /// System.arraycopy（同じ型どうし。重なっていてもよい）
    public func copyRange(from src: PrimArray, _ sp: Int, _ dp: Int, _ n: Int) {
        if src.kind == kind {
            (base + dp &* width).copyMemory(from: src.base + sp &* width, byteCount: n &* width)
        } else {
            let v = (0..<n).map { src[sp + $0] }
            for k in 0..<n { self[dp + k] = v[k] }
        }
    }
    /// 中身をまとめて入れ替える（数は同じであること）
    public func setAll(_ v: [Int64]) { for i in 0..<Swift.min(count, v.count) { self[i] = v[i] } }
    /// byte 配列の中身をそのまま（0〜255 で）取り出す
    public func bytes(_ off: Int = 0, _ n: Int? = nil) -> [UInt8] {
        let len = n ?? (count - off)
        if width == 1 { return [UInt8](UnsafeRawBufferPointer(start: base + off, count: len)) }
        return (0..<len).map { UInt8(truncatingIfNeeded: self[off + $0]) }
    }
}

public final class VMArray: VMObject {
    public var p: PrimArray
    public var r: [VMObject?]
    public let count: Int
    public let elem: UInt8   // 要素の型の 1 文字（I・J・L など。配列の配列も L）
    static let emptyPrim = PrimArray(kind: UInt8(ascii: "J"), count: 0)

    public init(cls: VMClass, count: Int) {
        self.count = count
        let d = cls.name.utf8
        let e = d[d.index(after: d.startIndex)]
        self.elem = (e == UInt8(ascii: "[")) ? UInt8(ascii: "L") : e
        if elem == UInt8(ascii: "L") {
            p = VMArray.emptyPrim; r = [VMObject?](repeating: nil, count: count)
            VMStats.arrayBytes &+= count &* 8
        } else {
            p = PrimArray(kind: elem, count: count); r = []
            VMStats.arrayBytes &+= count &* p.width
        }
        super.init(cls: cls)
    }
    deinit { VMStats.arrayBytes &-= elem == UInt8(ascii: "L") ? count &* 8 : count &* p.width }
    public var isRef: Bool { elem == UInt8(ascii: "L") }
}

/// java.lang.Class のオブジェクト
public final class VMClassObject: VMObject {
    public unowned let of: VMClass
    init(cls: VMClass, of: VMClass) {
        self.of = of
        super.init(cls: cls)
    }
}

public typealias NativeFn = (VM, Int) throws -> Void

public final class VMMethod {
    public let name: String
    public let desc: String
    public unowned let owner: VMClass
    public let access: UInt32
    public let code: DexCode?
    public var native: NativeFn?
    public let dex: DexFile?
    /// 引数の数（レジスタの数。long・double は 2、this も 1）
    public let argRegs: Int
    public let returnKind: UInt8   // V・I・J・F・D・Z・B・S・C・L
    public var vtableIndex = -1
    /// 呼ばれた回数（JIT のしきい値に使う）
    public var calls = 0
    /// 速くするために wasm に変えたもの（JIT.swift）。jitState: 0 まだ・1 変えた・2 変えない
    public var jit: JitCode?
    public var jitState: UInt8 = 0
    /// この dex の解決済みの表（呼ぶたびに辞書を引かないよう覚えておく）
    var dcache: DexCache?
    /// 中身がとても短いメソッド（フィールドを返すだけ・入れるだけ・何もしない・決まった数を返す）は、
    /// 呼ぶ側でその場で済ませる（Interpreter.swift の trivialCall）。trivKind: 0 まだ調べていない・1 ちがう・2 数を返す・3 物を返す・4 入れる・5 何もしない・6 決まった数
    var trivKind: UInt8 = 0
    var trivOp: UInt8 = 0
    var trivField: VMField?
    var trivConst: Int64 = 0

    public var isStatic: Bool { access & 0x0008 != 0 }
    public var isAbstract: Bool { access & 0x0400 != 0 }
    public var isPrivate: Bool { access & 0x0002 != 0 }
    public var key: String { name + desc }

    public init(name: String, desc: String, owner: VMClass, access: UInt32, code: DexCode?, native: NativeFn?, dex: DexFile?) {
        self.name = name; self.desc = desc; self.owner = owner; self.access = access
        self.code = code; self.native = native; self.dex = dex
        var n = (access & 0x0008 != 0) ? 0 : 1
        var i = desc.utf8.index(after: desc.utf8.startIndex)
        let u = desc.utf8
        while u[i] != UInt8(ascii: ")") {
            let c = u[i]
            if c == UInt8(ascii: "J") || c == UInt8(ascii: "D") { n += 2 } else { n += 1 }
            // 型を 1 つ読み飛ばす
            while u[i] == UInt8(ascii: "[") { i = u.index(after: i) }
            if u[i] == UInt8(ascii: "L") {
                while u[i] != UInt8(ascii: ";") { i = u.index(after: i) }
            }
            i = u.index(after: i)
        }
        argRegs = n
        let r = u[u.index(after: i)]
        returnKind = (r == UInt8(ascii: "[")) ? UInt8(ascii: "L") : r
    }

    public var fullName: String { "\(owner.name)->\(name)\(desc)" }
}

public final class VMField {
    public var access: UInt32 = 0x0001
    public let name: String
    public let type: String
    public unowned let owner: VMClass
    public let isStatic: Bool
    public let slot: Int
    public init(name: String, type: String, owner: VMClass, isStatic: Bool, slot: Int) {
        self.name = name; self.type = type; self.owner = owner; self.isStatic = isStatic; self.slot = slot
    }
}

public final class VMClass {
    public let name: String            // 記述子（Lfoo/Bar;）
    public var superClass: VMClass?
    public var interfaces: [VMClass] = []
    public var access: UInt32 = 0
    public let dex: DexFile?
    let def: DexClassDef?

    public var instanceFieldCount = 0
    public var fields: [String: VMField] = [:]    // 自分で宣言したもの（名前で）
    public var sp: [Int64] = []                   // static フィールド
    public var sr: [VMObject?] = []
    public var methods: [String: VMMethod] = [:]  // 自分で宣言したもの（名前+記述子）
    public var vtable: [VMMethod] = []
    var virtualCache: [String: VMMethod?] = [:]

    public enum InitState { case none, running, done }
    public var initState: InitState = .none
    /// <clinit> を動かしているスレッド（ほかのスレッドは終わるまで待つ）
    var initThread: JThread?
    public var isArray: Bool { name.hasPrefix("[") }
    public var isInterface: Bool { access & 0x0200 != 0 }
    public var componentType: VMClass?
    var classObj: VMClassObject?
    /// Swift で作った特別なオブジェクト（StringBuilder など）を作る関数
    public var factory: ((VMClass) -> VMObject)?

    public init(name: String, dex: DexFile?, def: DexClassDef?) {
        self.name = name; self.dex = dex; self.def = def
    }

    /// Java での名前（java.lang.String）
    static let primNames: [String: String] = ["Z": "boolean", "B": "byte", "C": "char", "S": "short", "I": "int",
                                               "J": "long", "F": "float", "D": "double", "V": "void"]
    public var javaName: String {
        if isArray { return String(name.map { $0 == "/" ? "." : $0 }) }
        // 数の型（Boolean.TYPE など）は Java の名前（本物の Class.getName と同じ。Kotlin の Boolean::class もこれを見る）
        if name.utf8.count == 1, let p = VMClass.primNames[name] { return p }
        var s = name
        if s.hasPrefix("L") && s.hasSuffix(";") { s = String(s.dropFirst().dropLast()) }
        return String(s.map { $0 == "/" ? "." : $0 })
    }

    public func isSubclass(of other: VMClass) -> Bool {
        if self === other { return true }
        if other.isInterface {
            var c: VMClass? = self
            while let k = c {
                for i in k.interfaces where i.isSubclass(of: other) { return true }
                c = k.superClass
            }
            return false
        }
        if other.isArray {
            guard isArray, let a = componentType, let b = other.componentType else { return false }
            if a.name.count == 1 || b.name.count == 1 { return a === b }
            return a.isSubclass(of: b)
        }
        var c = superClass
        while let k = c {
            if k === other { return true }
            c = k.superClass
        }
        return false
    }

    /// 名前でフィールドを探す（親クラス・インターフェースも）
    public func findField(_ name: String) -> VMField? {
        var c: VMClass? = self
        while let k = c {
            if let f = k.fields[name] { return f }
            for i in k.interfaces { if let f = i.findField(name) { return f } }
            c = k.superClass
        }
        return nil
    }

    /// 名前+記述子でメソッドを探す（親クラスへ）
    public func findMethod(_ key: String) -> VMMethod? {
        var c: VMClass? = self
        while let k = c {
            if let m = k.methods[key] { return m }
            c = k.superClass
        }
        return findInterfaceMethod(key)
    }

    func findInterfaceMethod(_ key: String) -> VMMethod? {
        var c: VMClass? = self
        while let k = c {
            for i in k.interfaces {
                if let m = i.methods[key] { return m }
                if let m = i.findInterfaceMethod(key) { return m }
            }
            c = k.superClass
        }
        return nil
    }

    /// 実際に呼ぶ（上書きされた）メソッド。インターフェースの default メソッドも
    public func findVirtual(_ key: String) -> VMMethod? {
        if let m = virtualCache[key] { return m }
        var found: VMMethod?
        var c: VMClass? = self
        while let k = c, found == nil {
            if let m = k.methods[key], !m.isStatic, !m.isAbstract { found = m }
            c = k.superClass
        }
        if found == nil, let m = findInterfaceMethod(key), !m.isAbstract { found = m }
        virtualCache[key] = .some(found)
        return found
    }
}

public final class VM {
    // MARK: レジスタのスタック
    // 以下 5 つ（stackSize・p・r・frameBuf と sp・depth・retP・retR）は「今 動いているスレッド」のもの。
    // スレッドを替える時に入れ替える（RealThreads.swift の JThread）
    public var stackSize: Int
    /// r・p の初めの値を入れてある所（今のスレッド）。上を使う前に growRegs で広げる
    var rInit = 0
    public var p: UnsafeMutablePointer<Int64>
    public var r: UnsafeMutablePointer<VMObject?>
    public var sp = 0           // 使っていない所の先頭
    public var retP: Int64 = 0  // 戻り値（数）
    public var retR: VMObject? // 戻り値（参照）
    public var depth = 0

    // MARK: クラス
    public var classes: [String: VMClass] = [:]
    /// adoptReal でやめた自作のクラス（本物を読んだ時に、自作のクラスの interfaces を付け替える）
    var adoptedOld: [String: VMClass] = [:]
    public var dexFiles: [DexFile] = []
    var dexClassIndex: [String: (DexFile, DexClassDef)] = [:]
    var shadowIndex: [String: (DexFile, DexClassDef)] = [:]
    /// dex の番号 → 解決済みのもの（dex ごと）
    var resolved: [ObjectIdentifier: DexCache] = [:]

    /// dex の中で native と書かれたメソッドの中身（クラス名 → 名前+記述子 → 関数）
    public var natives: [String: [String: NativeFn]] = [:]
    /// 時計（ナノ秒）。アプリ側で入れる
    public var nanoTime: () -> Int64 = { 0 }
    /// 本当の時刻（1970 年からのミリ秒）。System.currentTimeMillis・SQLite の now など
    public var wallMillis: (() -> Int64)?
    public func currentMillis() -> Int64 { (wallMillis?() ?? nanoTime() / 1_000_000) + clockSkew / 1_000_000 }
    /// Java から見える時計（System.nanoTime・タイマー）。待つ相手が何も無い時は、待つ代わりに時計を進める（clockSkew）
    public var clockSkew: Int64 = 0
    public func javaNanos() -> Int64 { nanoTime() + clockSkew }
    /// 何もせずに時間だけ過ぎる（スレッドが 1 本なので、ほかに見る人はいない）
    func skipTime(nanos: Int64) { if nanos > 0 { clockSkew += min(nanos, 3_600_000_000_000) } }
    /// インターネット（ページ → iPad のアプリ）に頼む。(頼み "open?host=…" など, 送る中身) → (番号 200 など, 返事)。無ければつながらない
    public var net: ((String, [UInt8]) -> (Int32, [UInt8]))?
    /// iPad の側のファイル（fs?op=…）。net と同じ道だが、鍵（GIL）を持ったまま呼ぶ
    public var hostCall: ((String, [UInt8]) -> (Int32, [UInt8]))?
    /// 部品の大きさをページで測る（View の番号, 横の MeasureSpec, 縦の MeasureSpec）→ (横, 縦) px。
    /// 横・縦が -1 なら、いまの画面での大きさ。無ければ（dexrun）見積もり
    public var measureHook: ((Int, Int32, Int32) -> (Int32, Int32)?)?
    /// 動画・音: (op, id, 中身, 数, 数) → 返事。中身はページが書きかえてよい（Host.media）
    public var mediaHook: ((Int32, Int32, inout [UInt8], Double, Int32) -> Int32)?
    /// アプリの onMeasure・onLayout を本当に動かす（Layout.swift）
    public var realLayout = true
    public var dbgAttr = false
    public var spinCount = 0
    /// 長く止まっている時（ページの 1 回の呼び出しが 20 秒を超えた時）に、今の場所を知らせて、その呼び出しを止める
    /// （ページは呼び出しが戻るまで画面もログも変わらないので、止めないと何も見えない）
    public var watchStart: Int64 = 0
    var watchNext = 0
    var watchFired = false
    public func watchReset() { watchStart = nanoTime(); watchFired = false; watchNext = executed &+ 20_000_000 }
    func watchCheck() throws {
        if watchFired { throw WatchdogStop() }
        watchNext = executed &+ 20_000_000
        guard watchStart > 0, nanoTime() - watchStart > 20_000_000_000 else { return }
        watchFired = true
        log("20 秒以上 動き続けたので止めました。その時の場所:")
        for m in frames.suffix(30).reversed() { log("    at " + m.fullName) }
        throw WatchdogStop()
    }
    var pumpDepth = 0
    /// 自作の部品（dexvm-framework.jar）の dex
    public var frameworkDex: DexFile?
    /// System.setProperty で入れたもの
    var props: [String: String] = [:]

    public var output: (String) -> Void = { print($0, terminator: "") }
    public var log: (String) -> Void = { print("[dexvm] " + $0) }
    /// 見つからないクラスやメソッドを（1 回ずつ）知らせる
    var warned = Set<String>()
    /// アプリの中にあったが、自作の部品に差し替えたクラス
    public var replaced = Set<String>()
    public var executed: Int = 0   // 実行した命令の数
    /// APK を読み込んだときの Android の部品の状態
    public var androidEnv: AndroidEnv?
    /// アプリのファイル置き場（Files.swift）
    public let vfs = VFS()
    /// Thread.currentThread() の答え
    public var mainThread: VMObject?
    /// 本物モードのスレッド（RealThreads.swift）: 鍵と待ち合わせ、今動いているスレッド
    var sched: Sched?
    var curThread: JThread?
    /// 今のスレッドのネイティブのスタックの下限（0 は調べない）
    var stackFloor: UInt = 0
    /// wasm のスレッド 1 本のスタック（1.5MB。前は 2MB。Java の呼び出し 1 段で約 1.2KB 使うので、別スレッドの深さは約 950 段）と、StackOverflowError を作るための残り
    static let threadStackBytes: UInt = 1536 << 10
    static let stackMargin: UInt = 384 << 10
    var nextThreadId: Int32 = 1
    var yieldAt = 0
    /// 試験（dexrun）: 全部のスレッドが待っている時は、待つ代わりに時計を進める
    public var virtualTime = false
    /// Host.runAs で動かしている「別のスレッド」（Thread.currentThread が返す）
    public var threadStack: [VMObject] = []
    /// 本物モード: start() されて、まだ動いていないスレッド（Looper が暇な時・待ちの間に順番に動かす）
    public var realThreads: [VMObject] = []
    public var workerThread: VMObject?
    /// View.getWindowToken が返す印（1 つだけ）
    public var windowToken: VMObject?
    /// 動いているメソッドの列（呼び出し元を調べる・例外の場所を出すため）
    /// 呼び出し中のメソッドの並び（depth 番目まで）。速さのため参照を数えない置き場にする
    public var frameBuf = UnsafeMutablePointer<Unmanaged<VMMethod>?>.allocate(capacity: 2600)
    public var frames: [VMMethod] {
        (0..<depth).compactMap { frameBuf[$0]?.takeUnretainedValue() }
    }

    var internTable: [[UInt16]: VMString] = [:]
    var nextHash: Int32 = 0x1234
    var identityHashes: [ObjectIdentifier: Int32] = [:]

    var tracedThrows: Set<String> = []
    /// 例外の文字（初めての例外だけ、作られた場所 at … と原因 Caused by もつける）
    public func throwableText(_ o: VMObject?) -> String {
        guard let o = o else { return "null" }
        let head = (try? toJavaString(o)) ?? "?"
        if tracedThrows.contains(head) || tracedThrows.count > 200 { return head }
        tracedThrows.insert(head)
        var out = [head], t: VMObject? = o, n = 0
        while let e = t, n < 6 {
            if n > 0 { out.append("Caused by: " + ((try? toJavaString(e)) ?? "?")) }
            if let f = e.cls.findField("dexvmTrace"), let tr = e.fr[f.slot] as? VMString, !tr.string.isEmpty { out.append(tr.string) }
            let c = e.cls.findField("cause").flatMap { e.fr[$0.slot] }
            t = c === e ? nil : c; n += 1
        }
        return out.joined(separator: "\n")
    }

    public init(stackSize: Int = 1 << 18) {
        self.stackSize = stackSize
        p = .allocate(capacity: stackSize)
        p.initialize(repeating: 0, count: stackSize)
        r = .allocate(capacity: stackSize)
        r.initialize(repeating: nil, count: stackSize)
        rInit = stackSize
        Builtins.install(self)
    }

    deinit {
        r.deinitialize(count: stackSize)
        r.deallocate()
        p.deallocate()
    }

    /// 自作の部品（dexvm-framework.jar）の中で、アプリの中の同じ名前のクラスより優先するもの（Wine の「組み込み DLL」と同じ考え）。
    /// androidx の AppCompat など、Android の奥深くを使う部品を、DexVM で動く作りに差し替える
    public static let replacePrefixes = ["Landroidx/appcompat/", "Landroidx/constraintlayout/", "Lcom/google/android/material/",
                                         "Landroidx/activity/EdgeToEdge", "Landroidx/cardview/",
                                         "Ljava/util/concurrent/Executors", "Ljava/util/concurrent/ThreadPoolExecutor", "Ljava/util/concurrent/ScheduledThreadPoolExecutor", "Ljava/util/concurrent/SynchronousQueue", "Ljava/util/concurrent/LinkedTransferQueue", "Ljava/security/SecureRandom;", "Ljava/security/MessageDigest;", "Ljavax/net/ssl/TrustManagerFactory;", "Ljavax/net/ssl/SSLContext;", "Ljava/util/ServiceLoader", "Llibcore/icu/LocaleData;", "Llibcore/icu/DecimalFormatData;", "Ljava/text/DecimalFormat;",
                                         "Landroidx/recyclerview/widget/RecyclerView", "Landroidx/recyclerview/widget/LinearLayoutManager",
                                         "Landroidx/recyclerview/widget/GridLayoutManager", "Landroidx/recyclerview/widget/StaggeredGridLayoutManager",
                                         "Landroidx/recyclerview/widget/DividerItemDecoration", "Landroidx/recyclerview/widget/DefaultItemAnimator",
                                         "Landroidx/recyclerview/widget/SimpleItemAnimator"]

    /// R8 で小さくされたアプリなら、画面の部品（androidx など）は差し替えない
    public var minifiedApp = false
    static let uiPrefixes = ["Landroidx/appcompat/", "Landroidx/constraintlayout/", "Lcom/google/android/material/",
                             "Landroidx/activity/EdgeToEdge", "Landroidx/cardview/", "Landroidx/recyclerview/"]

    /// dex の中に R8 の印（~~R8{）がある
    static func hasR8Marker(_ d: [UInt8]) -> Bool {
        let m: [UInt8] = Array("~~R8{".utf8)
        var i = d.count - m.count
        while i >= 0 {
            if d[i] == 0x7e && d[i + 1] == 0x7e && d[i + 2] == m[2] && d[i + 3] == m[3] && d[i + 4] == m[4] { return true }
            i -= 1
        }
        return false
    }

    public func addDex(_ dex: DexFile) {
        dexFiles.append(dex)
        let isFramework = dex.classDefs.contains { dex.types[$0.classIdx] == "Ldexvm/Host;" }
        if isFramework { frameworkDex = dex }
        for cd in dex.classDefs {
            let name = dex.types[cd.classIdx]
            if classes[name] != nil { if shadowIndex[name] == nil { shadowIndex[name] = (dex, cd) }; continue }
            if dexClassIndex[name] == nil { dexClassIndex[name] = (dex, cd); continue }
            // Android 本体の部品（android.*。android.support は除く）は、アプリの中に同じ名前があっても自作の方を使う。
            // R8 はアプリの中に本体の部品の抜け殻を作ることがある（例: ImageDecoder$OnHeaderDecodedListener）
            let platform = name.hasPrefix("Landroid/") && !name.hasPrefix("Landroid/support/")
            if isFramework && (platform || VM.replacePrefixes.contains(where: { name.hasPrefix($0) }))
                && !(minifiedApp && VM.uiPrefixes.contains(where: { name.hasPrefix($0) })) {
                if dexClassIndex[name]?.0 !== dex { replaced.insert(name) }
                dexClassIndex[name] = (dex, cd)
            }
        }
        resolved[ObjectIdentifier(dex)] = DexCache(dex)
    }

    func cache(_ dex: DexFile) -> DexCache { resolved[ObjectIdentifier(dex)]! }

    /// true なら、未実装の知らせに呼び出しの列も付ける
    public var traceWarn = false
    public var traceDepth = 10
    /// 試験用: 名前にこの文字を含むメソッドが呼ばれたらログに出す（dexrun の TRACEM=a,b）
    public var traceCalls: [String] = []
    /// にせのシステムで、呼ばれたのにまだ書いていないメソッド
    public var sysMissing = Set<String>()
    /// 本物モード: 中身の無い native の代わりに呼ぶ Java（dexvm.sys.jni.<クラス名の / と $ を _ に>）の static メソッド。nil は「無い」
    var jniForwards: [String: JniForward] = [:]
    /// ネイティブ部品（.so）の係（Native/NativeVM.swift の enableNative で作る）
    public var nativeRuntime: AnyObject?
    /// System.loadLibrary（false: 名前）・System.load（true: 場所）
    public var libraryLoader: ((String, Bool) throws -> Void)?
    /// 中身の native を Swift で用意してあるライブラリ（.so を読まない）
    public static var swiftLibs: Set<String> = ["sqliteJni"]
    /// 読んだ .so の中の、native メソッドに当たる関数（無ければ nil）
    public var nativeHook: ((String, String, String, Bool) throws -> NativeFn?)?
    /// true: Looper の待ちでは時計を進めずに戻る（ページ）。false: 時計を進める（dexrun）
    public var looperStopOnWait = false
    /// 主の Looper が待つ前に呼ぶ（試験の入力など）。入力を送ったら Java が動く。次に呼んでほしい時刻（Java の時計）を返す
    public var inputPollHook: (() throws -> Int64?)? = nil
    var classLoaderObj: VMObject?
    /// 本物モード: アプリの ClassLoader（DexFile.openDexFileNative）で読んだ dex
    var appDexes = Set<ObjectIdentifier>()
    var bootLoaderObj: VMObject?
    /// 控えの自作クラス（libcore に同じ名前のクラスがあれば、そちらを使う）
    public var weakClasses: [String: VMClass] = [:]
    public func makeWeak(_ name: String) {
        if let c = classes.removeValue(forKey: name) { weakClasses[name] = c }
    }

    /// 中身の無い native を Java で書いたもの（sysjar の dexvm.sys.jni.*）を探す。インスタンスのメソッドは this を最初の引数にした static。
    /// .method: それを呼ぶ / .zero: 代わりのクラスはあるがメソッドが無い（0・null・false を返す）/ .none: 代わりが無い
    enum JniForward { case method(VMMethod), zero, none }
    func jniForward(_ owner: String, _ name: String, _ desc: String, isStatic: Bool) throws -> JniForward {
        let key = owner + "->" + name + desc
        if let f = jniForwards[key] { return f }
        var f = JniForward.none
        let inner = owner.dropFirst().dropLast().map { $0 == "/" || $0 == "$" ? "_" : $0 }
        let fname = "Ldexvm/sys/jni/" + String(inner) + ";"
        if (try? findClass(fname)) != nil, let fc = classes[fname] {
            f = .zero
            // this の型は元のクラス。public でないクラスは Java で名前を書けないので Object でもよい
            let fdesc = isStatic ? desc : "(" + owner + desc.dropFirst()
            let odesc = isStatic ? desc : "(Ljava/lang/Object;" + desc.dropFirst()
            if let m = fc.methods[name + fdesc] ?? fc.methods[name + odesc], m.isStatic {
                try ensureInit(fc)
                f = .method(m)
            }
        }
        jniForwards[key] = f
        return f
    }

    public func warnOnce(_ s: String) {
        if warned.insert(s).inserted {
            log(s)
            if traceWarn { for m in frames.suffix(8).reversed() { log("    at " + m.fullName) } }
        }
    }

    // MARK: クラスを読み込む

    public func findClass(_ name: String) throws -> VMClass {
        if let c = classes[name] { return c }
        if name.hasPrefix("[") {
            let c = VMClass(name: name, dex: nil, def: nil)
            c.superClass = try findClass("Ljava/lang/Object;")
            c.componentType = try findClass(String(name.dropFirst()))
            c.interfaces = [try findClass("Ljava/lang/Cloneable;"), try findClass("Ljava/io/Serializable;")]
            c.initState = .done
            c.access = 0x0001
            classes[name] = c
            return c
        }
        if name.count == 1 {
            // 基本型（I・J など）
            let c = VMClass(name: name, dex: nil, def: nil)
            c.initState = .done
            classes[name] = c
            return c
        }
        guard let (dex, def) = dexClassIndex[name] else {
            // 本物（libcore）が無い時だけ使う自作クラス
            if let w = weakClasses[name] { classes[name] = w; return w }
            warnOnce("未実装のクラス: \(name)")
            throw try makeThrow("Ljava/lang/NoClassDefFoundError;", name)
        }
        let c = VMClass(name: name, dex: dex, def: def)
        c.access = def.access
        classes[name] = c
        do {
            try link(c, dex, def)
        } catch {
            classes[name] = nil
            throw error
        }
        if let old = adoptedOld.removeValue(forKey: name) {
            for k in classes.values where k.interfaces.contains(where: { $0 === old }) {
                k.interfaces = k.interfaces.map { $0 === old ? c : $0 }
            }
        }
        return c
    }

    private func link(_ c: VMClass, _ dex: DexFile, _ def: DexClassDef) throws {
        if let s = def.superIdx { c.superClass = try findClass(dex.types[s]) }
        c.interfaces = try def.interfaces.map { try findClass(dex.types[$0]) }
        // フィールド
        var slot = c.superClass?.instanceFieldCount ?? 0
        for f in def.instanceFields {
            let fr = dex.fields[f.fieldIdx]
            let name = dex.strings[fr.nameIdx]
            let vf = VMField(name: name, type: dex.types[fr.typeIdx], owner: c, isStatic: false, slot: slot)
            vf.access = f.access
            c.fields[name] = vf
            slot += 1
        }
        c.instanceFieldCount = slot
        for (i, f) in def.staticFields.enumerated() {
            let fr = dex.fields[f.fieldIdx]
            let name = dex.strings[fr.nameIdx]
            let vf = VMField(name: name, type: dex.types[fr.typeIdx], owner: c, isStatic: true, slot: i)
            vf.access = f.access
            c.fields[name] = vf
        }
        c.sp = [Int64](repeating: 0, count: def.staticFields.count)
        c.sr = [VMObject?](repeating: nil, count: def.staticFields.count)
        for (i, v) in def.staticValues.enumerated() where i < def.staticFields.count {
            switch v {
            case .int(let x): c.sp[i] = x
            case .float(let x): c.sp[i] = Int64(x)
            case .double(let x): c.sp[i] = Int64(bitPattern: x)
            case .string(let s): c.sr[i] = intern(dex.stringsUTF16[s])
            case .type(let t): c.sr[i] = try classObject(findClass(dex.types[t]))
            default: break
            }
        }
        // メソッド
        for em in def.directMethods + def.virtualMethods {
            let name = dex.methodName(em.methodIdx), desc = dex.methodDesc(em.methodIdx)
            // natives の表にあれば、native でなくても Swift の方を使う（上書き）
            var native: NativeFn? = natives[c.name]?[name + desc]
            if em.access & 0x0100 != 0 {   // native
                if native == nil {
                    let full = "\(c.name)->\(name)\(desc)"
                    let owner = c.name, isStatic = em.access & 0x0008 != 0
                    native = { vm, a in
                        if let h = vm.nativeHook, let f = try h(owner, name, desc, isStatic) { try f(vm, a); return }
                        if VM.realFramework {
                            switch try vm.jniForward(owner, name, desc, isStatic: isStatic) {
                            case .method(let f): try vm.call(f, argBase: a); return
                            case .zero:
                                vm.warnOnce("[jni] 仮の答え（0・null）: \(full)")
                                vm.retP = 0; vm.retR = nil; return
                            case .none: break
                            }
                        }
                        vm.warnOnce("未実装のネイティブメソッド: \(full)")
                        throw try vm.makeThrow("Ljava/lang/UnsatisfiedLinkError;", full)
                    }
                }
            }
            c.methods[name + desc] = VMMethod(name: name, desc: desc, owner: c, access: em.access, code: native == nil ? em.code : nil, native: native, dex: dex)
        }
        if c.name == "Ljava/util/concurrent/ThreadPoolExecutor;" { shortenKeepAlive(c) }
        buildVTable(c)
    }

    func buildVTable(_ c: VMClass) {
        var vt = c.superClass?.vtable ?? []
        // 親の表に同じ名前があるかは、親を上にたどって methods（辞書）で探す（表を頭から比べると、
        // View の子のように表が大きいクラスで文字の比べっこが何万回にもなり、起動の時間の大半を使っていた）
        for m in c.methods.values where !m.isStatic && !m.isPrivate && m.name != "<init>" {
            var slot = -1
            var k = c.superClass
            while let x = k {
                if let sm = x.methods[m.key], !sm.isStatic, !sm.isPrivate {
                    let i = sm.vtableIndex
                    if i >= 0 && i < vt.count && vt[i] === sm { slot = i }
                    else if let j = vt.firstIndex(where: { $0.key == m.key }) { slot = j }   // 念のため（ここには来ないはず）
                    break
                }
                k = x.superClass
            }
            if slot >= 0 {
                vt[slot] = m; m.vtableIndex = slot
            } else {
                m.vtableIndex = vt.count; vt.append(m)
            }
        }
        c.vtable = vt
    }

    /// static 初期化（<clinit>）を必要なら走らせる
    @inline(__always)
    nonisolated(unsafe) public static var clinitLog = true
    public func ensureInit(_ c: VMClass) throws {
        if c.initState == .done { return }
        try runClinit(c)
    }

    func runClinit(_ c: VMClass) throws {
        if c.initState == .running, let t = c.initThread, t !== curThread {
            // ほかのスレッドが <clinit> の途中: 終わるまで待つ（本物の ClassLinker と同じ）
            while c.initState == .running && c.initThread != nil { _ = try blockCurrent(deadline: nil) { c.initState != .running || c.initThread == nil } }
            return
        }
        if c.initState != .none { return }   // 実行中（同じスレッドから）はそのまま
        c.initState = .running
        c.initThread = curThread
        defer { c.initThread = nil }
        if let s = c.superClass { try ensureInit(s) }
        if let m = c.methods["<clinit>()V"] {
            do { _ = try invoke(m, args: []) }
            catch let e as JavaThrow {
                if VM.clinitLog {
                    // どこから使われて失敗したか（呼んだ側を 8 個まで）
                    let callers = frames.suffix(9).reversed().filter { !($0.owner === c && $0.name == "<clinit>") }.prefix(8).map { "    at " + $0.owner.javaName + "." + $0.name }.joined(separator: "\n")
                    log("[clinit] 失敗: \(c.javaName): \(e.obj.cls.javaName)" + (callers.isEmpty ? "" : "\n" + callers))
                }
                throw e
            }
        }
        c.initState = .done
    }

    // MARK: オブジェクトを作る

    public func newObject(_ c: VMClass) -> VMObject {
        var k: VMClass? = c
        while let x = k {
            if let f = x.factory { return f(c) }
            k = x.superClass
        }
        return VMObject(cls: c)
    }

    public func newArray(_ c: VMClass, _ n: Int) -> VMArray { VMArray(cls: c, count: n) }

    public func newArray(_ desc: String, _ n: Int) throws -> VMArray { VMArray(cls: try findClass(desc), count: n) }

    lazy var stringClass: VMClass = try! findClass("Ljava/lang/String;")

    public func str(_ s: String) -> VMString { VMString(cls: stringClass, chars: Array(s.utf16)) }
    public func str(_ u: [UInt16]) -> VMString { VMString(cls: stringClass, chars: u) }

    public func intern(_ u: [UInt16]) -> VMString {
        if let s = internTable[u] { return s }
        let s = str(u)
        internTable[u] = s
        return s
    }

    public func classObject(_ c: VMClass) throws -> VMClassObject {
        if let o = c.classObj { return o }
        let o = VMClassObject(cls: try findClass("Ljava/lang/Class;"), of: c)
        c.classObj = o
        return o
    }

    public func identityHash(_ o: VMObject) -> Int32 {
        let id = ObjectIdentifier(o)
        if let h = identityHashes[id] { return h }
        nextHash = nextHash &* 1103515245 &+ 12345
        let h = (nextHash >> 1) & 0x7fff_ffff
        identityHashes[id] = h
        return h
    }

    // MARK: 例外を作る

    /// 例外のオブジェクトを作って JavaThrow にする（Throwable(String) を呼ぶ）
    public func makeThrow(_ cls: String, _ msg: String? = nil) throws -> JavaThrow {
        if traceWarn { log("throw \(cls) \(msg ?? "")"); for m in frames.suffix(traceDepth).reversed() { log("    at " + m.fullName) } }
        let c = try findClass(cls)
        try ensureInit(c)
        let o = newObject(c)
        if let ctor = c.findMethod("<init>(Ljava/lang/String;)V") {
            _ = try invoke(ctor, args: [.ref(o), .ref(msg.map { str($0) })])
        }
        return JavaThrow(obj: o)
    }

    // MARK: Swift から呼ぶ

    public enum Arg {
        case int(Int64)
        case ref(VMObject?)
    }

    /// メソッドを呼ぶ。戻り値は retP / retR
    /// args はレジスタ 1 つずつ（long・double は .int(値), .int(0) の 2 つにする）
    @discardableResult
    public func invoke(_ m: VMMethod, args: [Arg]) throws -> Int64 {
        let base = sp
        defer { sp = base }
        ensureRegs(base &+ args.count &+ 64)
        var i = base
        for a in args {
            switch a {
            case .int(let v): p[i] = v; r[i] = nil; i += 1
            case .ref(let o): r[i] = o; p[i] = o == nil ? 0 : 1; i += 1
            }
        }
        _ = i
        try call(m, argBase: base)
        return retP
    }

    /// 仮想メソッドを名前で呼ぶ（toString など）
    public func invokeVirtual(_ obj: VMObject, _ key: String, args: [Arg] = []) throws {
        guard let m = obj.cls.findVirtual(key) else {
            throw VMFatal(description: "メソッドがありません: \(obj.cls.name)->\(key)")
        }
        try invoke(m, args: [.ref(obj)] + args)
    }

    /// 文字列にする（String.valueOf(Object) と同じ）
    public func toJavaString(_ o: VMObject?) throws -> String {
        guard let o = o else { return "null" }
        if let s = o as? VMString { return s.string }
        try invokeVirtual(o, "toString()Ljava/lang/String;")
        return (retR as? VMString)?.string ?? "null"
    }

    /// main(String[]) を持つクラスを探す（最初に見つかったもの）
    public func findMainClass() -> String? {
        for dex in dexFiles {
            for cd in dex.classDefs {
                for m in cd.directMethods where m.access & 0x0008 != 0 {
                    if dex.methodName(m.methodIdx) == "main" && dex.methodDesc(m.methodIdx) == "([Ljava/lang/String;)V" {
                        return dex.types[cd.classIdx]
                    }
                }
            }
        }
        return nil
    }

    /// static void main(String[]) を探して動かす（クラス名が空なら探す）
    public func runMain(_ className: String) throws {
        var className = className
        if className.isEmpty {
            guard let n = findMainClass() else { throw VMFatal(description: "main を持つクラスが見つかりません") }
            className = n
            log("\(n) の main を動かします")
        }
        let c = try findClass(className)
        try ensureInit(c)
        guard let m = c.methods["main([Ljava/lang/String;)V"] else {
            throw VMFatal(description: "\(className) に main がありません")
        }
        // 本物のアプリのプロセス: ActivityThread.main の前に RuntimeInit.commonInit が例外の係を入れる
        let app = className == "Landroid/app/ActivityThread;"
        if app { installCrashHandlers() }
        do {
            try invoke(m, args: [.ref(try newArray("[Ljava/lang/String;", 0))])
        } catch let t as JavaThrow where app {
            // 主のスレッドで受け止められなかった例外: 係へ（ふつうはここでアプリが終わる）。係が戻ってきたら、今まで通り外へ
            try dispatchUncaughtOnCurrent(t.obj)
            throw t
        }
    }
}

/// dex の番号ごとに解決したものを覚えておく
final class DexCache {
    var classes: [VMClass?]
    var methods: [VMMethod?]
    var fields: [VMField?]
    var strings: [VMString?]
    init(_ d: DexFile) {
        classes = [VMClass?](repeating: nil, count: d.types.count)
        methods = [VMMethod?](repeating: nil, count: d.methods.count)
        fields = [VMField?](repeating: nil, count: d.fields.count)
        strings = [VMString?](repeating: nil, count: d.strings.count)
    }
}
