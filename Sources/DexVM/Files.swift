// Files.swift — アプリのファイル置き場
// java.io.File（UnixFileSystem）や Context.getFilesDir などが使う。
// アプリのデータ（/data/user/0/パッケージ名・Android/data/パッケージ名）と共有ストレージ（/storage/emulated/0）は、
// iPad の側（選んだフォルダの「DexVM アプリのデータ」「DexVM ダウンロード」）に置く（HostFS）。それ以外はメモリの中だけ

/// iPad の側のファイル。vm.hostCall("fs?op=…", 中身) で読み書きする（鍵 GIL を持ったまま。1 回は数 ms）
public final class HostFS {
    let call: (String, [UInt8]) -> (Int32, [UInt8])
    public init(_ call: @escaping (String, [UInt8]) -> (Int32, [UInt8])) { self.call = call }
    /// 数え: 頼んだ回数・読んだバイト・書いたバイト
    public var calls = 0, readBytes = 0, wroteBytes = 0
    static let chunk = 1 << 20
    /// 場所は 16 進で送る（どの道を通っても名前が変わらないように。+ や空白・日本語もそのまま届く）
    static func enc(_ s: String) -> String {
        let h = Array("0123456789abcdef")
        var out = ""
        for b in s.utf8 { out.append(h[Int(b >> 4)]); out.append(h[Int(b & 15)]) }
        return out
    }
    func req(_ op: String, _ root: String, _ p: String, _ extra: String = "", _ body: [UInt8] = []) -> (Int32, [UInt8]) {
        calls += 1
        return call("fs?op=\(op)&root=\(root)&p=\(HostFS.enc(p))\(extra)", body)
    }
    /// フォルダの中身（下の段も全部）。iPad の側が対応していなければ nil
    public func ls(_ root: String, _ p: String) -> [(dir: Bool, rel: String, size: Int, mtime: Int64)]? {
        let (c, b) = req("ls", root, p)
        guard c == 200 else { return nil }
        var out: [(Bool, String, Int, Int64)] = []
        for line in String(decoding: b, as: UTF8.self).split(separator: "\n") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard f.count >= 2 else { continue }
            if f[0] == "d" { out.append((true, String(f[1]), 0, 0)) }
            else if f.count >= 4 { out.append((false, String(f[1]), Int(f[2]) ?? 0, Int64(f[3]) ?? 0)) }
        }
        return out.map { (dir: $0.0, rel: $0.1, size: $0.2, mtime: $0.3) }
    }
    public func read(_ root: String, _ p: String, off: Int, len: Int) -> [UInt8]? {
        var out: [UInt8] = []; out.reserveCapacity(len)
        var o = off
        while out.count < len {
            let n = min(HostFS.chunk, len - out.count)
            let (c, b) = req("read", root, p, "&off=\(o)&len=\(n)")
            guard c == 200 else { return out.isEmpty ? nil : out }
            out += b; o += b.count; readBytes += b.count
            if b.count < n { break }
        }
        return out
    }
    /// off の所に書く（size があれば最後にその大きさにする）
    @discardableResult public func write(_ root: String, _ p: String, off: Int, _ b: [UInt8], size: Int? = nil) -> Bool {
        var o = 0
        let step = 8 << 20
        repeat {
            let n = min(step, b.count - o)
            let last = o + n >= b.count
            let sz = last ? size.map { "&size=\($0)" } ?? "" : ""
            let (c, _) = req("write", root, p, "&off=\(off + o)" + sz, Array(b[o..<o + n]))
            guard c == 200 else { return false }
            wroteBytes += n; o += n
        } while o < b.count
        return true
    }
    /// まるごと置き換える（iPad の側は一時ファイルに書いて入れ替える）
    @discardableResult public func put(_ root: String, _ p: String, _ b: [UInt8]) -> Bool {
        if b.count > 8 << 20 { return write(root, p, off: 0, b, size: b.count) }
        wroteBytes += b.count
        return req("put", root, p, "", b).0 == 200
    }
    @discardableResult public func setSize(_ root: String, _ p: String, _ n: Int) -> Bool { req("write", root, p, "&off=0&size=\(n)").0 == 200 }
    @discardableResult public func rm(_ root: String, _ p: String) -> Bool { req("rm", root, p).0 == 200 }
    @discardableResult public func mkdir(_ root: String, _ p: String) -> Bool { req("mkdir", root, p).0 == 200 }
    @discardableResult public func mv(_ root: String, _ p: String, _ root2: String, _ p2: String) -> Bool {
        req("mv", root, p, "&root2=\(root2)&p2=\(HostFS.enc(p2))").0 == 200
    }
}

/// ファイルの中身の表。本物の端末のファイル（フォントなど大きいもの）は「あとで読む」形で置ける（lazy）。
/// 中身を頼まれた時に初めて読む。大きさ・あるかどうか・map は読まずに答える。
/// iPad の側に置く場所（loc が答える）のファイルは、小さいものは中身をメモリにも持ち（閉じた時に iPad へ書く）、
/// 大きいもの（4 MB より上）はメモリに持たず、読み書きのたびに iPad の側の一部を読み書きする
public final class FileTable: Sequence {
    var data: [String: [UInt8]] = [:]
    var lazy: [String: (size: Int, load: () -> [UInt8]?)] = [:]
    public var host: HostFS?
    /// 端末の場所 → iPad の側の（置き場, 場所）。nil ならメモリだけ
    public var loc: (String) -> (String, String)? = { _ in nil }
    /// 中身をメモリに持たず iPad の側だけにあるファイル（大きさ）
    var onHost: [String: Int] = [:]
    /// メモリにあって、iPad の側へまだ書いていないもの
    var dirtyHost = Set<String>()
    /// 続けて書いた分をまとめて送るための溜め（大きいファイル）
    var pend: [String: (off: Int, b: [UInt8])] = [:]
    /// 読んだ所の近く（大きいファイルを少しずつ読む時、1 MB ずつまとめて読む）
    var rwin: [String: (off: Int, b: [UInt8])] = [:]
    static let cacheMax = 4 << 20, keepMax = 512 << 10, pendMax = 1 << 20, winSize = 1 << 20

    func hostLoc(_ p: String) -> (String, String)? { host == nil ? nil : loc(p) }

    public subscript(_ p: String) -> [UInt8]? {
        get {
            if let d = data[p] { return d }
            if let l = lazy[p] { let d = l.load() ?? []; data[p] = d; lazy[p] = nil; return d }
            if let n = onHost[p], let (r, rel) = hostLoc(p) {
                flushPend(p)
                let d = host!.read(r, rel, off: 0, len: n) ?? []
                if n <= FileTable.cacheMax { data[p] = d; onHost[p] = nil; rwin[p] = nil }
                return d
            }
            return nil
        }
        set {
            guard let nv = newValue else { removeValue(forKey: p); return }
            lazy[p] = nil
            if let (r, rel) = hostLoc(p) {
                pend[p] = nil; rwin[p] = nil
                if nv.count > FileTable.cacheMax {
                    host!.put(r, rel, nv); data[p] = nil; onHost[p] = nv.count; dirtyHost.remove(p)
                } else { data[p] = nv; onHost[p] = nil; dirtyHost.insert(p) }
            } else { data[p] = nv }
        }
    }
    public func has(_ p: String) -> Bool { data[p] != nil || lazy[p] != nil || onHost[p] != nil }
    public func size(_ p: String) -> Int? { data[p]?.count ?? lazy[p]?.size ?? onHost[p] }
    /// 中身を読む手だて（読まずに渡す。map で使う）
    public func loader(_ p: String) -> (() -> [UInt8])? {
        if let d = data[p] { return { d } }
        if let l = lazy[p] { return { l.load() ?? [] } }
        if onHost[p] != nil { return { [weak self] in self?[p] ?? [] } }
        return nil
    }
    /// メモリに持たず iPad の側にある大きなファイルを、一部ずつ読む手だて（大きさ, 読む）。それ以外は nil
    public func ranged(_ p: String) -> (size: Int, read: (Int, Int) -> [UInt8]?)? {
        guard data[p] == nil, let n = onHost[p], hostLoc(p) != nil else { return nil }
        return (n, { [weak self] off, len in
            guard let b = self?.pread(p, off, len), b.count == len else { return nil }
            return b
        })
    }
    public var keys: [String] { Array(data.keys) + Array(lazy.keys) + Array(onHost.keys) }
    /// 中身をその場で書き換える（写しを作らない。大きいファイルに少しずつ書く時、毎回まるごと写すと遅い）
    public func modify<R>(_ p: String, _ f: (inout [UInt8]) -> R) -> R {
        if data[p] == nil, let l = lazy[p] { data[p] = l.load() ?? []; lazy[p] = nil }
        if data[p] == nil, onHost[p] != nil {
            _ = self[p]
            if data[p] == nil {   // 大きくてメモリに持たないもの: まるごと読んで書き直す（めったに無い）
                var d = self[p] ?? []
                let r = f(&d); self[p] = d; return r
            }
        }
        let r = f(&data[p, default: []])
        if hostLoc(p) != nil { dirtyHost.insert(p); if (data[p]?.count ?? 0) > FileTable.cacheMax { spill(p) } }
        return r
    }
    /// メモリにある大きくなったファイルを iPad の側へ移す（これからは読み書きのたびに iPad の側を使う）
    func spill(_ p: String) {
        guard let d = data[p], let (r, rel) = hostLoc(p) else { return }
        if host!.put(r, rel, d) { data[p] = nil; onHost[p] = d.count; dirtyHost.remove(p) }
    }
    /// off から最大 len バイト読む（終わりより後なら空）
    public func pread(_ p: String, _ off: Int, _ len: Int) -> [UInt8]? {
        // 端末の大きなファイル（core-oj.jar など 1MB 以上）は、まるごと読んで持たず、使う所だけ読む
        if data[p] == nil, let l = lazy[p], l.size >= 1 << 20, let rl = VM.systemFileRange, p.hasPrefix("/system/") || p.hasPrefix("/apex/") {
            guard off < l.size, len > 0 else { return [] }
            let k = Swift.min(len, l.size - off)
            if let w = rwin[p], off >= w.off, off + k <= w.off + w.b.count { return Array(w.b[(off - w.off)..<(off - w.off + k)]) }
            let want = Swift.min(Swift.max(k, 64 << 10), l.size - off)
            if let b = rl(p, off, want), b.count == want {
                if want > k { rwin[p] = (off, b) }
                return b.count > k ? Array(b[0..<k]) : b
            }
        }
        if data[p] == nil, lazy[p] != nil { _ = self[p] }
        if let d = data[p] {
            guard off < d.count, len > 0 else { return [] }
            return Array(d[off..<Swift.min(d.count, off + len)])
        }
        guard let n = onHost[p], let (r, rel) = hostLoc(p) else { return nil }
        guard off < n, len > 0 else { return [] }
        let k = Swift.min(len, n - off)
        if let w = rwin[p], off >= w.off, off + k <= w.off + w.b.count { return Array(w.b[(off - w.off)..<(off - w.off + k)]) }
        flushPend(p)
        let want = Swift.min(Swift.max(k, FileTable.winSize), n - off)
        guard let b = host!.read(r, rel, off: off, len: want) else { return nil }
        if want > k { rwin[p] = (off, b) }
        return b.count > k ? Array(b[0..<k]) : b
    }
    /// off の所に書く（足りなければ 0 で伸ばす）
    public func pwrite(_ p: String, _ off: Int, _ bytes: [UInt8]) {
        if let n = onHost[p], hostLoc(p) != nil {
            rwin[p] = nil
            if let q = pend[p], q.off + q.b.count == off, q.b.count + bytes.count <= FileTable.pendMax {
                pend[p]!.b.append(contentsOf: bytes)
            } else {
                flushPend(p); pend[p] = (off, bytes)
            }
            onHost[p] = Swift.max(n, off + bytes.count)
            if pend[p]!.b.count >= FileTable.pendMax { flushPend(p) }
            return
        }
        modify(p) { data in
            let end = off + bytes.count
            if end > data.count { data.append(contentsOf: repeatElement(0, count: end - data.count)) }
            data.replaceSubrange(off..<end, with: bytes)
        }
    }
    /// 大きさを変える（切る・0 で伸ばす）
    public func setSize(_ p: String, _ len: Int) {
        if onHost[p] != nil, let (r, rel) = hostLoc(p) {
            flushPend(p); rwin[p] = nil
            host!.setSize(r, rel, len); onHost[p] = len
            return
        }
        modify(p) { d in
            if d.count > len { d.removeSubrange(len...) } else { d.append(contentsOf: repeatElement(0, count: len - d.count)) }
        }
    }
    func flushPend(_ p: String) {
        guard let q = pend.removeValue(forKey: p), let (r, rel) = hostLoc(p) else { return }
        host!.write(r, rel, off: q.off, q.b)
    }
    /// iPad の側へ書き出す（閉じた時・fsync の時）。書いた後、少し大きいものはメモリから外す
    public func flush(_ p: String) {
        flushPend(p)
        guard dirtyHost.contains(p) else { return }
        guard let d = data[p], let (r, rel) = hostLoc(p) else { dirtyHost.remove(p); return }
        if host!.put(r, rel, d) {
            dirtyHost.remove(p)
            if d.count > FileTable.keepMax { data[p] = nil; onHost[p] = d.count }
        }
    }
    public func flushAll() {
        for p in Array(dirtyHost) + Array(pend.keys) { flush(p) }
    }
    /// 中身をまるごと読む（メモリに持たない。SQLite が自分のメモリに持つ時）
    public func readAll(_ p: String) -> [UInt8]? {
        if let d = data[p] { return d }
        if let l = lazy[p] { return l.load() }
        guard let n = onHost[p], let (r, rel) = hostLoc(p) else { return nil }
        flushPend(p)
        return host!.read(r, rel, off: 0, len: n)
    }
    /// これからは中身をメモリに持たず、書いた所だけ iPad の側へ送る形にする（SQLite のファイル）
    public func direct(_ p: String) {
        guard onHost[p] == nil, let (r, rel) = hostLoc(p) else { return }
        if data[p] == nil, lazy[p] != nil { _ = self[p] }
        if let d = data[p] {
            if dirtyHost.contains(p) { host!.put(r, rel, d) }
            data[p] = nil; onHost[p] = d.count; dirtyHost.remove(p)
        } else {
            host!.setSize(r, rel, 0); onHost[p] = 0
        }
    }
    /// iPad の側のファイルを、中身を読まずに表へ入れる（起動の時）
    func addHost(_ p: String, size: Int) { data[p] = nil; lazy[p] = nil; onHost[p] = size }
    @discardableResult public func removeValue(forKey p: String) -> [UInt8]? {
        let had = has(p)
        let d = data.removeValue(forKey: p); lazy[p] = nil; onHost[p] = nil
        pend[p] = nil; rwin[p] = nil; dirtyHost.remove(p)
        if had, let (r, rel) = hostLoc(p) { host!.rm(r, rel) }
        return d ?? (had ? [] : nil)
    }
    /// 名前を変える（同じ名前があれば置き換える）
    @discardableResult public func move(_ f: String, _ t: String) -> Bool {
        guard has(f) else { return false }
        if f == t { return true }
        if let (r1, a) = hostLoc(f), let (r2, b) = hostLoc(t) {
            flush(f)
            if data[f] != nil && dirtyHost.contains(f) { spill(f) }
            // 置き換えられる方の表を消す（iPad の側は mv が置き換える）
            data[t] = nil; lazy[t] = nil; onHost[t] = nil; pend[t] = nil; rwin[t] = nil; dirtyHost.remove(t)
            if host!.mv(r1, a, r2, b) {
                if let d = data.removeValue(forKey: f) { data[t] = d }
                if let n = onHost.removeValue(forKey: f) { onHost[t] = n }
                rwin[f] = nil
                return true
            }
        }
        let d = self[f] ?? []
        _ = removeValue(forKey: t)
        self[t] = d
        _ = removeValue(forKey: f)
        return true
    }
    /// フォルダの名前を変えた時、中のファイルの表も移す（iPad の側はフォルダごと移した後）
    func rekey(_ f: String, _ t: String) {
        let pre = f + "/"
        func move<V>(_ d: inout [String: V]) {
            for k in Array(d.keys) where k.hasPrefix(pre) { d[t + k.dropFirst(f.count)] = d.removeValue(forKey: k) }
        }
        move(&data); move(&onHost); move(&pend); move(&rwin)
        var lz = lazy; move(&lz); lazy = lz
        for k in Array(dirtyHost) where k.hasPrefix(pre) { dirtyHost.remove(k); dirtyHost.insert(t + k.dropFirst(f.count)) }
    }
    public func makeIterator() -> Dictionary<String, [UInt8]>.Iterator { data.makeIterator() }
}

public final class VFS {
    public var dirs: Set<String> = ["/"]
    public let files = FileTable()
    public var mtime: [String: Int64] = [:]
    /// 開いているファイル（番号 → 場所・読み書きの位置・書けるか・追記か）
    public struct Open {
        var path: String; var pos: Int; var write: Bool; var append: Bool
        /// 書いた（閉じた時に共有ストレージなら iPad へ書き出す）
        var wrote = false
        init(path: String, pos: Int, write: Bool, append: Bool) { self.path = path; self.pos = pos; self.write = write; self.append = append }
    }
    public var fds: [Int32: Open] = [:]
    /// 書いたが、同じファイルをほかでまだ開いているので書き出しを待っているもの（全部閉じたら書き出す）
    public var pendingExport = Set<String>()
    var nextFd: Int32 = 100
    /// 中身が変わった（保存が要る）
    public var dirty = false

    public static func norm(_ p: String) -> String {
        var out: [Substring] = []
        for part in p.split(separator: "/") {
            if part == "." || part.isEmpty { continue }
            if part == ".." { _ = out.popLast(); continue }
            out.append(part)
        }
        // Android と同じく /data/data は /data/user/0 と同じ場所（本物はシンボリックリンク）
        if out.count >= 2 && out[0] == "data" && out[1] == "data" { out.replaceSubrange(0..<2, with: ["data", "user", "0"]) }
        // /sdcard も /storage/emulated/0 と同じ場所
        if out.first == "sdcard" { out.replaceSubrange(0..<1, with: ["storage", "emulated", "0"]) }
        return "/" + out.joined(separator: "/")
    }
    public static func parent(_ p: String) -> String {
        guard let i = p.lastIndex(of: "/"), i != p.startIndex else { return "/" }
        return String(p[..<i])
    }
    public func mkdirs(_ p: String) {
        let top = VFS.norm(p)
        var p = top, made = false
        while !dirs.contains(p) { dirs.insert(p); p = VFS.parent(p); made = true }
        if made { hostMkdir(top) }
    }
    /// 作ったフォルダを iPad の側にも作る（空のフォルダも残す）
    public func hostMkdir(_ p: String) {
        if let (r, rel) = files.hostLoc(p) { files.host!.mkdir(r, rel) }
    }
    /// 本物の端末のファイルを置く（親のフォルダも作る）
    public func mount(_ p: String, _ bytes: [UInt8]) {
        let p = VFS.norm(p)
        mkdirs(VFS.parent(p)); files[p] = bytes
    }
    /// 読むのはあとで（大きさだけ先に知らせる）
    public func mountLazy(_ p: String, size: Int, _ load: @escaping () -> [UInt8]?) {
        let p = VFS.norm(p)
        mkdirs(VFS.parent(p)); files.data[p] = nil; files.lazy[p] = (size, load)
    }
    public func exists(_ p: String) -> Bool { dirs.contains(p) || files.has(p) }
    public func list(_ p: String) -> [String]? {
        guard dirs.contains(p) else { return nil }
        let pre = p == "/" ? "/" : p + "/"
        var out: [String] = []
        for d in dirs where d.hasPrefix(pre) && d != p && !d.dropFirst(pre.count).contains("/") { out.append(String(d.dropFirst(pre.count))) }
        for f in files.keys where f.hasPrefix(pre) && !f.dropFirst(pre.count).contains("/") { out.append(String(f.dropFirst(pre.count))) }
        return out.sorted()
    }
    public func remove(_ p: String) -> Bool {
        if files.removeValue(forKey: p) != nil { return true }
        if dirs.contains(p), list(p)?.isEmpty ?? false {
            dirs.remove(p)
            if let (r, rel) = files.hostLoc(p) { files.host!.rm(r, rel) }
            return true
        }
        return false
    }
    /// フォルダの名前を変える（中身ごと）
    public func moveDir(_ f: String, _ t: String) {
        let pre = f + "/"
        if let (r1, a) = files.hostLoc(f), let (r2, b) = files.hostLoc(t) {
            for k in files.keys where k.hasPrefix(pre) { files.flush(k) }
            if files.host!.mv(r1, a, r2, b) {
                for d in dirs where d == f || d.hasPrefix(pre) { dirs.remove(d); dirs.insert(t + d.dropFirst(f.count)) }
                files.rekey(f, t)
                for k in Array(mtime.keys) where k.hasPrefix(pre) { mtime[t + k.dropFirst(f.count)] = mtime.removeValue(forKey: k) }
                return
            }
        }
        for d in dirs where d == f || d.hasPrefix(pre) { dirs.remove(d); dirs.insert(t + d.dropFirst(f.count)); hostMkdir(t + d.dropFirst(f.count)) }
        for k in files.keys where k.hasPrefix(pre) { files.move(k, t + k.dropFirst(f.count)) }
    }

    /// iPad の側の置き場の決まり: アプリのデータ（/data/user/0/pkg → app の pkg/data、Android/data/pkg → app の pkg/external）
    /// と共有ストレージ（/storage/emulated/0 の Android/ 以外 → shared）。ほかのアプリの Android/ はメモリだけ
    public static func hostMap(_ p: String, _ pkg: String) -> (String, String)? {
        // アプリの APK（16〜25 MB）は iPad の側の隠しフォルダに置き、使う所だけ読む（wasm のメモリにまるごと持たない）
        if p == "/data/app/" + pkg + "/base.apk" { return ("app", pkg + "/.apk/base.apk") }
        let d = "/data/user/0/" + pkg
        if p == d { return ("app", pkg + "/data") }
        if p.hasPrefix(d + "/") { return ("app", pkg + "/data" + p.dropFirst(d.count)) }
        let root = "/storage/emulated/0"
        guard p.hasPrefix(root + "/") else { return nil }
        let e = root + "/Android/data/" + pkg
        if p == e { return ("app", pkg + "/external") }
        if p.hasPrefix(e + "/") { return ("app", pkg + "/external" + p.dropFirst(e.count)) }
        if p == root + "/Android" || p.hasPrefix(root + "/Android/") { return nil }
        return ("shared", String(p.dropFirst(root.count + 1)))
    }
    static func devPath(_ root: String, _ rel: String, _ pkg: String) -> String? {
        if root == "shared" { return rel.isEmpty ? nil : "/storage/emulated/0/" + rel }
        for (pre, dev) in [(pkg + "/data", "/data/user/0/" + pkg), (pkg + "/external", "/storage/emulated/0/Android/data/" + pkg)] {
            if rel == pre { return dev }
            if rel.hasPrefix(pre + "/") { return dev + rel.dropFirst(pre.count) }
        }
        return nil
    }
    public private(set) var hostPkg: String?
    /// iPad の側を使い始める（中身は読まずに、名前と大きさだけ表に入れる）。iPad の側が対応していなければ false
    @discardableResult public func attachHost(_ h: HostFS, pkg: String) -> Bool {
        guard hostPkg == nil else { return files.host != nil }
        hostPkg = pkg
        guard let a = h.ls("app", pkg), let sh = h.ls("shared", "") else { return false }
        for (root, list) in [("app", a), ("shared", sh)] {
            for e in list {
                guard let dev = VFS.devPath(root, e.rel, pkg) else { continue }
                if e.dir { var q = dev; while !dirs.contains(q) { dirs.insert(q); q = VFS.parent(q) } }
                else {
                    var q = VFS.parent(dev); while !dirs.contains(q) { dirs.insert(q); q = VFS.parent(q) }
                    if !files.has(dev) { files.addHost(dev, size: e.size); if e.mtime > 0 { mtime[dev] = e.mtime } }
                }
            }
        }
        // 前からメモリにある物（起動の時に作ったフォルダ・ファイル）も iPad の側へ
        files.host = h
        files.loc = { VFS.hostMap($0, pkg) }
        for d in dirs.sorted() where files.hostLoc(d) != nil { hostMkdir(d) }
        for k in files.data.keys where files.hostLoc(k) != nil { files.dirtyHost.insert(k) }
        files.flushAll()
        return true
    }
}

extension Builtins {
    static func installFiles(_ vm: VM) {
        // FileChannel の鍵（lock）: スレッドもほかのプロセスも無いので、いつも取れる
        let FC = "Lsun/nio/ch/FileChannelImpl;"
        vm.natives[FC, default: [:]]["initIDs()J"] = { vm, _ in vm.ret(Int64(4096)) }
        vm.natives["Lsun/nio/ch/NativeThread;", default: [:]]["current()J"] = { vm, _ in vm.ret(Int64(0)) }
        vm.natives["Lsun/nio/ch/NativeThread;", default: [:]]["signal(J)V"] = { _, _ in }
        let lockFn: NativeFn = { vm, a in
            let c = try vm.findClass("Lsun/nio/ch/FileLockImpl;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            try vm.invoke(c.findMethod("<init>(Ljava/nio/channels/FileChannel;JJZ)V")!,
                          args: [.ref(o), .ref(vm.aR(a, 0)), .int(vm.aJ(a, 1)), .int(0), .int(vm.aJ(a, 3)), .int(0), .int(Int64(vm.aI(a, 5)))])
            vm.ret(o)
        }
        vm.natives[FC, default: [:]]["lock(JJZ)Ljava/nio/channels/FileLock;"] = lockFn
        vm.natives[FC, default: [:]]["tryLock(JJZ)Ljava/nio/channels/FileLock;"] = lockFn
        vm.natives["Lsun/nio/ch/FileLockImpl;", default: [:]]["release()V"] = { _, _ in }
        let U = "Ljava/io/UnixFileSystem;"
        func path(_ vm: VM, _ f: VMObject?) throws -> String {
            let f = try vm.nn(f)
            guard let pf = f.cls.findField("path"), let s = f.fr[pf.slot] as? VMString else { return "/" }
            return VFS.norm(s.string)
        }
        var n: [String: NativeFn] = [:]
        n["initIDs()V"] = { _, _ in }
        n["canonicalize0(Ljava/lang/String;Z)Ljava/lang/String;"] = { vm, a in vm.ret(VFS.norm(try vm.nnS(vm.aR(a, 1)).string)) }
        n["getBooleanAttributes0(Ljava/lang/String;)I"] = { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string)
            vm.ret(Int32(vm.vfs.dirs.contains(p) ? 5 : vm.vfs.files.has(p) ? 3 : 0))
        }
        n["createDirectory0(Ljava/io/File;)Z"] = { vm, a in
            let p = try path(vm, vm.aR(a, 1))
            if vm.vfs.exists(p) || !vm.vfs.dirs.contains(VFS.parent(p)) { vm.ret(false); return }
            vm.vfs.dirs.insert(p); vm.ret(true)
        }
        n["createFileExclusively0(Ljava/lang/String;)Z"] = { vm, a in
            let p = VFS.norm(try vm.nnS(vm.aR(a, 1)).string)
            if vm.vfs.exists(p) { vm.ret(false); return }
            guard vm.vfs.dirs.contains(VFS.parent(p)) else { throw try vm.makeThrow("Ljava/io/IOException;", "No such file or directory") }
            vm.vfs.files[p] = []; vm.ret(true)
        }
        n["getLastModifiedTime0(Ljava/io/File;)J"] = { vm, a in vm.ret(vm.vfs.mtime[try path(vm, vm.aR(a, 1))] ?? 0) }
        n["setLastModifiedTime0(Ljava/io/File;J)Z"] = { vm, a in
            let p = try path(vm, vm.aR(a, 1)); vm.vfs.mtime[p] = vm.aJ(a, 2); vm.ret(vm.vfs.exists(p))
        }
        n["getNameMax0(Ljava/lang/String;)J"] = { vm, _ in vm.ret(Int64(255)) }
        n["getSpace0(Ljava/io/File;I)J"] = { vm, _ in vm.ret(Int64(1) << 32) }
        n["list0(Ljava/io/File;)[Ljava/lang/String;"] = { vm, a in
            guard let l = vm.vfs.list(try path(vm, vm.aR(a, 1))) else { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[Ljava/lang/String;", l.count)
            for (i, s) in l.enumerated() { arr.r[i] = vm.str(s) }
            vm.ret(arr)
        }
        n["setPermission0(Ljava/io/File;IZZ)Z"] = { vm, a in vm.ret(vm.vfs.exists(try path(vm, vm.aR(a, 1)))) }
        n["setReadOnly0(Ljava/io/File;)Z"] = { vm, a in vm.ret(vm.vfs.exists(try path(vm, vm.aR(a, 1)))) }
        for (k, f) in n { vm.natives[U, default: [:]][k] = f }
        installLinuxFiles(vm)
    }

    /// libcore の Os（Linux）のファイルの所（open・read・write・stat など）
    static func installLinuxFiles(_ vm: VM) {
        let L = "Llibcore/io/Linux;", FD = "Ljava/io/FileDescriptor;"
        let ENOENT: Int32 = 2, EBADF: Int32 = 9, EEXIST: Int32 = 17, EISDIR: Int32 = 21, ENOTDIR: Int32 = 20, ENOTEMPTY: Int32 = 39
        func errno(_ vm: VM, _ fn: String, _ e: Int32) throws -> Error {
            let c = try vm.findClass("Landroid/system/ErrnoException;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>(Ljava/lang/String;I)V")!, args: [.ref(o), .ref(vm.str(fn)), .int(Int64(e))])
            return JavaThrow(obj: o)
        }
        func fdNum(_ vm: VM, _ o: VMObject?) -> Int32 {
            guard let o = o, let f = o.cls.findField("descriptor") else { return -1 }
            return Int32(truncatingIfNeeded: o.fp[f.slot])
        }
        func newFd(_ vm: VM, _ n: Int32) throws -> VMObject {
            let c = try vm.findClass(FD); try vm.ensureInit(c)
            let o = vm.newObject(c)
            _ = try vm.invoke(c.findMethod("<init>()V")!, args: [.ref(o)])
            if let f = c.findField("descriptor") { o.fp[f.slot] = Int64(n) }
            return o
        }
        func spath(_ vm: VM, _ o: VMObject?) throws -> String { VFS.norm(try vm.nnS(o).string) }
        // FileChannel の大きさ・位置（FileDispatcherImpl。ICU のデータを map する前に大きさを聞く）
        let FDI = "Lsun/nio/ch/FileDispatcherImpl;"
        vm.natives[FDI, default: [:]]["size0(Ljava/io/FileDescriptor;)J"] = { vm, a in
            guard let o = vm.vfs.fds[fdNum(vm, vm.aR(a, 0))] else { throw try errno(vm, "fstat", EBADF) }
            vm.ret(Int64(vm.vfs.files.size(o.path) ?? 0))
        }
        vm.natives[FDI, default: [:]]["seek0(Ljava/io/FileDescriptor;J)J"] = { vm, a in
            let n = fdNum(vm, vm.aR(a, 0))
            guard var o = vm.vfs.fds[n] else { throw try errno(vm, "lseek", EBADF) }
            let to = vm.aJ(a, 1)
            if to >= 0 { o.pos = Int(to); vm.vfs.fds[n] = o }
            vm.ret(Int64(o.pos))
        }
        func stat(_ vm: VM, _ p: String, _ fn: String) throws -> VMObject {
            let fs = vm.vfs
            let isDir = fs.dirs.contains(p)
            guard isDir || fs.files.has(p) else { throw try errno(vm, fn, ENOENT) }
            let size = Int64(fs.files.size(p) ?? 4096)
            let mt = (fs.mtime[p] ?? 0) / 1000
            let c = try vm.findClass("Landroid/system/StructStat;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            let mode: Int64 = isDir ? 0o40771 : 0o100660
            func J(_ v: Int64) -> [VM.Arg] { [.int(v), .int(0)] }
            var args: [VM.Arg] = [.ref(o)]
            args += J(0); args += J(Int64(p.hashValue & 0xffffff)); args.append(.int(mode)); args += J(1)
            args.append(.int(Int64(VM.appUid))); args.append(.int(Int64(VM.appUid)))
            for v in [0, size, mt, mt, mt, 4096, (size + 511) / 512] { args += J(v) }
            _ = try vm.invoke(c.findMethod("<init>(JJIJIIJJJJJJJ)V")!, args: args)
            return o
        }
        // 配列（byte[]）から n バイト読む / 書く
        func bytesOf(_ arr: VMObject?, _ off: Int, _ n: Int) -> [UInt8] {
            guard let a = arr as? VMArray else { return [] }
            return (off..<off + n).map { UInt8(truncatingIfNeeded: a.p[$0]) }
        }
        func put(_ arr: VMObject?, _ off: Int, _ b: ArraySlice<UInt8>) {
            guard let a = arr as? VMArray else { return }
            for (i, x) in b.enumerated() { a.p[off + i] = Int64(Int8(bitPattern: x)) }
        }
        func doRead(_ vm: VM, _ n: Int32, _ arr: VMObject?, _ off: Int, _ cnt: Int, at: Int?) throws -> Int32 {
            guard var o = vm.vfs.fds[n] else { throw try errno(vm, "read", EBADF) }
            if vm.vfs.dirs.contains(o.path) { throw try errno(vm, "read", EISDIR) }
            let pos = at ?? o.pos
            let data = vm.vfs.files.pread(o.path, pos, cnt) ?? []
            if data.isEmpty { return cnt == 0 ? 0 : -1 }
            let k = data.count
            put(arr, off, data[0..<k])
            if at == nil { o.pos += k; vm.vfs.fds[n] = o }
            return Int32(k)
        }
        func doWrite(_ vm: VM, _ n: Int32, _ bytes: [UInt8], at: Int?) throws -> Int32 {
            guard var o = vm.vfs.fds[n], o.write else { throw try errno(vm, "write", EBADF) }
            let pos = at ?? (o.append ? (vm.vfs.files.size(o.path) ?? 0) : o.pos)
            let end = pos + bytes.count
            vm.vfs.files.pwrite(o.path, pos, bytes)
            vm.vfs.mtime[o.path] = vm.currentMillis()
            o.wrote = true
            if at == nil { o.pos = end }
            vm.vfs.fds[n] = o
            vm.vfs.dirty = true
            return Int32(bytes.count)
        }
        // FileChannel の読み書き（FileDispatcherImpl。中身は直接バッファの番地 = NativeMem で渡ってくる）
        func rawRead(_ vm: VM, _ n: Int32, _ addr: Int64, _ cnt: Int, at: Int?) throws -> Int32 {
            guard var o = vm.vfs.fds[n] else { throw try errno(vm, "read", EBADF) }
            let pos = at ?? o.pos
            let data = vm.vfs.files.pread(o.path, pos, cnt) ?? []
            if data.isEmpty { return cnt == 0 ? 0 : -1 }   // -1 = IOStatus.EOF
            let k = data.count
            _ = NativeMem.write(addr, data)
            if at == nil { o.pos += k; vm.vfs.fds[n] = o }
            return Int32(k)
        }
        let FCI = "Lsun/nio/ch/FileChannelImpl;"
        let fdA: (VM, Int) -> Int32 = { vm, a in fdNum(vm, vm.aR(a, 0)) }
        vm.natives[FDI, default: [:]]["read0(Ljava/io/FileDescriptor;JI)I"] = { vm, a in
            vm.ret(try rawRead(vm, fdA(vm, a), vm.aJ(a, 1), Int(vm.aI(a, 3)), at: nil))
        }
        vm.natives[FDI, default: [:]]["pread0(Ljava/io/FileDescriptor;JIJ)I"] = { vm, a in
            vm.ret(try rawRead(vm, fdA(vm, a), vm.aJ(a, 1), Int(vm.aI(a, 3)), at: Int(vm.aJ(a, 4))))
        }
        vm.natives[FDI, default: [:]]["write0(Ljava/io/FileDescriptor;JI)I"] = { vm, a in
            let b = NativeMem.read(vm.aJ(a, 1), Int(vm.aI(a, 3))) ?? []
            vm.ret(try doWrite(vm, fdA(vm, a), b, at: nil))
        }
        vm.natives[FDI, default: [:]]["pwrite0(Ljava/io/FileDescriptor;JIJ)I"] = { vm, a in
            let b = NativeMem.read(vm.aJ(a, 1), Int(vm.aI(a, 3))) ?? []
            vm.ret(try doWrite(vm, fdA(vm, a), b, at: Int(vm.aJ(a, 4))))
        }
        vm.natives[FDI, default: [:]]["truncate0(Ljava/io/FileDescriptor;J)I"] = { vm, a in
            let num = fdA(vm, a)
            guard var o = vm.vfs.fds[num] else { throw try errno(vm, "ftruncate", EBADF) }
            vm.vfs.files.setSize(o.path, Int(vm.aJ(a, 1)))
            o.wrote = true; vm.vfs.fds[num] = o; vm.vfs.dirty = true
            vm.ret(Int32(0))
        }
        vm.natives[FDI, default: [:]]["force0(Ljava/io/FileDescriptor;Z)I"] = { vm, a in
            if let o = vm.vfs.fds[fdA(vm, a)] { vm.vfs.files.flush(o.path) }
            vm.ret(Int32(0))
        }
        vm.natives[FDI, default: [:]]["lock0(Ljava/io/FileDescriptor;ZJJZ)I"] = { vm, _ in vm.ret(Int32(0)) }   // 0 = LOCKED
        vm.natives[FDI, default: [:]]["release0(Ljava/io/FileDescriptor;JJ)V"] = { _, _ in }
        vm.natives[FDI, default: [:]]["preClose0(Ljava/io/FileDescriptor;)V"] = { _, _ in }
        vm.natives[FDI, default: [:]]["close0(Ljava/io/FileDescriptor;)V"] = { vm, a in
            if let o = vm.vfs.fds.removeValue(forKey: fdA(vm, a)) { vm.closedFd(o) }
        }
        vm.natives[FDI, default: [:]]["closeIntFD(I)V"] = { vm, a in
            if let o = vm.vfs.fds.removeValue(forKey: vm.aI(a, 0)) { vm.closedFd(o) }
        }
        vm.natives[FCI, default: [:]]["position0(Ljava/io/FileDescriptor;J)J"] = { vm, a in
            let num = fdNum(vm, vm.aR(a, 1))
            guard var o = vm.vfs.fds[num] else { throw try errno(vm, "lseek", EBADF) }
            let to = vm.aJ(a, 2)
            if to >= 0 { o.pos = Int(to); vm.vfs.fds[num] = o }
            vm.ret(Int64(o.pos))
        }
        vm.natives[FCI, default: [:]]["transferTo0(Ljava/io/FileDescriptor;JJLjava/io/FileDescriptor;)J"] = { vm, _ in vm.ret(Int64(-4)) }   // UNSUPPORTED（Java の写し方に任せる）
        let IOU = "Lsun/nio/ch/IOUtil;"
        vm.natives[IOU, default: [:]]["fdVal(Ljava/io/FileDescriptor;)I"] = { vm, a in vm.ret(fdNum(vm, vm.aR(a, 0))) }
        vm.natives[IOU, default: [:]]["setfdVal(Ljava/io/FileDescriptor;I)V"] = { vm, a in
            if let o = vm.aR(a, 0), let f = o.cls.findField("descriptor") { o.fp[f.slot] = Int64(vm.aI(a, 1)) }
        }
        vm.natives[IOU, default: [:]]["iovMax()I"] = { vm, _ in vm.ret(Int32(16)) }
        vm.natives[IOU, default: [:]]["fdLimit()I"] = { vm, _ in vm.ret(Int32(1024)) }
        vm.natives[IOU, default: [:]]["configureBlocking(Ljava/io/FileDescriptor;Z)V"] = { _, _ in }
        vm.natives["Lsun/nio/ch/FileKey;", default: [:]]["init(Ljava/io/FileDescriptor;)V"] = { vm, a in
            guard let me = vm.aR(a, 0), let o = vm.vfs.fds[fdNum(vm, vm.aR(a, 1))] else { return }
            var h: UInt64 = 1469598103934665603
            for b in o.path.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
            if let f = me.cls.findField("st_dev") { me.fp[f.slot] = 1 }
            if let f = me.cls.findField("st_ino") { me.fp[f.slot] = Int64(bitPattern: h) }
        }
        var n: [String: NativeFn] = [:]
        n["open(Ljava/lang/String;II)\(FD)"] = { vm, a in
            let p = try spath(vm, vm.aR(a, 1)); let fl = vm.aI(a, 2)
            let fs = vm.vfs
            let acc = fl & 3, creat = fl & 0x40 != 0, excl = fl & 0x80 != 0, trunc = fl & 0x200 != 0, app = fl & 0x400 != 0
            if fs.dirs.contains(p) {
                if acc != 0 { throw try errno(vm, "open", EISDIR) }
            } else if !fs.files.has(p) {
                if !creat { throw try errno(vm, "open", ENOENT) }
                if !fs.dirs.contains(VFS.parent(p)) { throw try errno(vm, "open", fs.files.has(VFS.parent(p)) ? ENOTDIR : ENOENT) }
                fs.files[p] = []; fs.mtime[p] = vm.currentMillis(); fs.dirty = true
            } else if creat && excl { throw try errno(vm, "open", EEXIST) }
            if trunc && acc != 0 { fs.files[p] = []; fs.dirty = true }
            let num = fs.nextFd; fs.nextFd += 1
            fs.fds[num] = VFS.Open(path: p, pos: 0, write: acc != 0, append: app)
            vm.ret(try newFd(vm, num))
        }
        n["close(\(FD))V"] = { vm, a in
            let num = fdNum(vm, vm.aR(a, 1))
            if let o = vm.vfs.fds.removeValue(forKey: num) { vm.closedFd(o) }
        }
        n["readBytes(\(FD)Ljava/lang/Object;II)I"] = { vm, a in
            vm.ret(try doRead(vm, fdNum(vm, vm.aR(a, 1)), vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4)), at: nil))
        }
        n["preadBytes(\(FD)Ljava/lang/Object;IIJ)I"] = { vm, a in
            vm.ret(try doRead(vm, fdNum(vm, vm.aR(a, 1)), vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4)), at: Int(vm.aJ(a, 5))))
        }
        n["writeBytes(\(FD)Ljava/lang/Object;II)I"] = { vm, a in
            vm.ret(try doWrite(vm, fdNum(vm, vm.aR(a, 1)), bytesOf(vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))), at: nil))
        }
        n["pwriteBytes(\(FD)Ljava/lang/Object;IIJ)I"] = { vm, a in
            vm.ret(try doWrite(vm, fdNum(vm, vm.aR(a, 1)), bytesOf(vm.aR(a, 2), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))), at: Int(vm.aJ(a, 5))))
        }
        n["lseek(\(FD)JI)J"] = { vm, a in
            let num = fdNum(vm, vm.aR(a, 1))
            guard var o = vm.vfs.fds[num] else { throw try errno(vm, "lseek", EBADF) }
            let off = Int(vm.aJ(a, 2)), wh = vm.aI(a, 4)
            let size = vm.vfs.files.size(o.path) ?? 0
            o.pos = wh == 0 ? off : wh == 1 ? o.pos + off : size + off
            vm.vfs.fds[num] = o
            vm.ret(Int64(o.pos))
        }
        n["fstat(\(FD))Landroid/system/StructStat;"] = { vm, a in
            guard let o = vm.vfs.fds[fdNum(vm, vm.aR(a, 1))] else { throw try errno(vm, "fstat", EBADF) }
            vm.ret(try stat(vm, o.path, "fstat"))
        }
        n["stat(Ljava/lang/String;)Landroid/system/StructStat;"] = { vm, a in vm.ret(try stat(vm, spath(vm, vm.aR(a, 1)), "stat")) }
        n["lstat(Ljava/lang/String;)Landroid/system/StructStat;"] = { vm, a in vm.ret(try stat(vm, spath(vm, vm.aR(a, 1)), "lstat")) }
        // ディスクの大きさ（StorageManager・WorkManager などが見る）: 64GB のうち 32GB 空いている、と答える
        func statvfs(_ vm: VM) throws -> VMObject {
            let c = try vm.findClass("Landroid/system/StructStatVfs;"); try vm.ensureInit(c)
            let o = vm.newObject(c)
            let bs: Int64 = 4096, blocks: Int64 = 64 << 30 / 4096, free: Int64 = 32 << 30 / 4096
            var args: [VM.Arg] = [.ref(o)]
            for v in [bs, bs, blocks, free, free, 1 << 20, 1 << 19, 1 << 19, 0, 0, 255] { args += [.int(v), .int(0)] }
            _ = try vm.invoke(c.findMethod("<init>(JJJJJJJJJJJ)V")!, args: args)
            return o
        }
        n["statvfs(Ljava/lang/String;)Landroid/system/StructStatVfs;"] = { vm, a in vm.ret(try statvfs(vm)) }
        n["fstatvfs(\(FD))Landroid/system/StructStatVfs;"] = { vm, a in vm.ret(try statvfs(vm)) }
        n["ftruncate(\(FD)J)V"] = { vm, a in
            guard let o = vm.vfs.fds[fdNum(vm, vm.aR(a, 1))] else { throw try errno(vm, "ftruncate", EBADF) }
            let num = fdNum(vm, vm.aR(a, 1))
            vm.vfs.files.setSize(o.path, Int(vm.aJ(a, 2)))
            var o2 = o; o2.wrote = true; vm.vfs.fds[num] = o2
            vm.vfs.dirty = true
        }
        n["access(Ljava/lang/String;I)Z"] = { vm, a in
            let p = try spath(vm, vm.aR(a, 1))
            if !vm.vfs.exists(p) { throw try errno(vm, "access", ENOENT) }
            vm.ret(true)
        }
        n["mkdir(Ljava/lang/String;I)V"] = { vm, a in
            let p = try spath(vm, vm.aR(a, 1))
            if vm.vfs.exists(p) { throw try errno(vm, "mkdir", EEXIST) }
            if !vm.vfs.dirs.contains(VFS.parent(p)) { throw try errno(vm, "mkdir", ENOENT) }
            vm.vfs.dirs.insert(p); vm.vfs.hostMkdir(p); vm.vfs.dirty = true
        }
        let rm: NativeFn = { vm, a in
            let p = try spath(vm, vm.aR(a, 1))
            if !vm.vfs.exists(p) { throw try errno(vm, "remove", ENOENT) }
            if !vm.vfs.remove(p) { throw try errno(vm, "remove", ENOTEMPTY) }
            vm.vfs.dirty = true
        }
        n["remove(Ljava/lang/String;)V"] = rm
        n["unlink(Ljava/lang/String;)V"] = rm
        n["rename(Ljava/lang/String;Ljava/lang/String;)V"] = { vm, a in
            let f = try spath(vm, vm.aR(a, 1)), t = try spath(vm, vm.aR(a, 2))
            let fs = vm.vfs
            if fs.files.has(f) { fs.files.move(f, t); fs.mtime[t] = fs.mtime[f]; fs.dirty = true; return }
            guard fs.dirs.contains(f) else { throw try errno(vm, "rename", ENOENT) }
            fs.moveDir(f, t)
            fs.dirty = true
        }
        for k in ["fsync(\(FD))V", "fdatasync(\(FD))V"] {
            n[k] = { vm, a in if let o = vm.vfs.fds[fdNum(vm, vm.aR(a, 1))] { vm.vfs.files.flush(o.path) } }
        }
        for k in ["chmod(Ljava/lang/String;I)V", "posix_fallocate(\(FD)JJ)V"] { n[k] = { _, _ in } }
        n["realpath(Ljava/lang/String;)Ljava/lang/String;"] = { vm, a in vm.ret(try spath(vm, vm.aR(a, 1))) }
        n["readlink(Ljava/lang/String;)Ljava/lang/String;"] = { vm, a in vm.ret(try spath(vm, vm.aR(a, 1))) }
        n["isatty(\(FD))Z"] = { vm, _ in vm.ret(false) }
        n["fcntlVoid(\(FD)I)I"] = { vm, _ in vm.ret(Int32(0)) }
        n["fcntlInt(\(FD)II)I"] = { vm, _ in vm.ret(Int32(0)) }
        n["ioctlInt(\(FD)I)I"] = { vm, _ in vm.ret(Int32(0)) }
        n["umaskImpl(I)I"] = { vm, _ in vm.ret(Int32(0o077)) }
        n["dup(\(FD))\(FD)"] = { vm, a in
            guard let o = vm.vfs.fds[fdNum(vm, vm.aR(a, 1))] else { throw try errno(vm, "dup", EBADF) }
            let num = vm.vfs.nextFd; vm.vfs.nextFd += 1; vm.vfs.fds[num] = o
            vm.ret(try newFd(vm, num))
        }
        n["android_fdsan_exchange_owner_tag(\(FD)JJ)V"] = { _, _ in }
        n["android_fdsan_get_owner_tag(\(FD))J"] = { vm, _ in vm.ret(Int64(0)) }
        n["android_fdsan_get_tag_type(J)Ljava/lang/String;"] = { vm, _ in vm.ret("") }
        n["android_fdsan_get_tag_value(J)J"] = { vm, _ in vm.ret(Int64(0)) }
        n["strerror(I)Ljava/lang/String;"] = { vm, a in
            let e = vm.aI(a, 1)
            vm.ret([2: "No such file or directory", 9: "Bad file descriptor", 13: "Permission denied", 17: "File exists",
                    20: "Not a directory", 21: "Is a directory", 39: "Directory not empty"][e] ?? "Error \(e)")
        }
        n["nativeGetpid()I"] = { vm, _ in vm.ret(Int32(4242)) }
        n["nativeGettid()I"] = { vm, _ in let id = vm.curThread?.id ?? 1; vm.ret(id <= 1 ? Int32(4242) : 4242 + id) }
        n["nativeGetuid()I"] = { vm, _ in vm.ret(VM.appUid) }
        for (k, f) in n { vm.natives[L, default: [:]][k] = f }

        vm.natives[FD, default: [:]]["getAppend(I)Z"] = { vm, a in vm.ret(vm.vfs.fds[vm.aI(a, 0)]?.append ?? false) }
        vm.natives[FD, default: [:]]["isSocket(I)Z"] = { vm, _ in vm.ret(false) }
        vm.natives[FD, default: [:]]["sync()V"] = { vm, a in
            if let me = vm.aR(a, 0), let f = me.cls.findField("descriptor"), let o = vm.vfs.fds[Int32(truncatingIfNeeded: me.fp[f.slot])] { vm.vfs.files.flush(o.path) }
        }
        vm.natives["Llibcore/io/AsynchronousCloseMonitor;", default: [:]]["signalBlockedThreads(\(FD))V"] = { _, _ in }
        // FileInputStream: fd フィールドの FileDescriptor から
        func fisOpen(_ vm: VM, _ a: Int) -> (Int32, VFS.Open)? {
            let me = vm.aR(a, 0)!
            guard let f = me.cls.findField("fd") else { return nil }
            let num = fdNum(vm, me.fr[f.slot])
            return vm.vfs.fds[num].map { (num, $0) }
        }
        let FIS = "Ljava/io/FileInputStream;"
        vm.natives[FIS, default: [:]]["available0()I"] = { vm, a in
            guard let (_, o) = fisOpen(vm, a) else { vm.ret(Int32(0)); return }
            vm.ret(Int32(max(0, (vm.vfs.files.size(o.path) ?? 0) - o.pos)))
        }
        vm.natives[FIS, default: [:]]["length0()J"] = { vm, a in vm.ret(Int64(fisOpen(vm, a).flatMap { vm.vfs.files.size($0.1.path) } ?? 0)) }
        vm.natives[FIS, default: [:]]["position0()J"] = { vm, a in vm.ret(Int64(fisOpen(vm, a)?.1.pos ?? 0)) }
        vm.natives[FIS, default: [:]]["skip0(J)J"] = { vm, a in
            guard var (num, o) = fisOpen(vm, a) else { vm.ret(Int64(0)); return }
            let size = vm.vfs.files.size(o.path) ?? 0
            let k = max(0, min(Int(vm.aJ(a, 1)), size - o.pos))
            o.pos += k; vm.vfs.fds[num] = o; vm.ret(Int64(k))
        }
    }
}

extension VM {
    /// 共有ストレージ（/storage/emulated/0。アプリの Android/ は除く）に書いて閉じたファイルを、iPad の側（選んだフォルダの「DexVM ダウンロード」）へ書き出す。
    /// 同じファイルをほかでまだ開いていれば、全部閉じた時に書き出す。同じ名前は上書き（途中まで書いた物は最後に書き出す物で置き換わる）
    nonisolated(unsafe) public static var exportEnabled = true
    /// fd を閉じた。書いた物なら書き出しを待つ印を付け、同じファイルの fd がもう 1 つも開いていなければ書き出す
    /// （読み書きで開いただけの fd が残っていても待つ。NewPipe の合成は書く fd を先に閉じ、読む fd を後で閉じる）
    func closedFd(_ o: VFS.Open) {
        if o.wrote || vfs.files.dirtyHost.contains(o.path) || vfs.files.pend[o.path] != nil { vfs.files.flush(o.path) }
        if vfs.files.hostLoc(o.path) != nil { return }   // iPad の側に直接書いている（書き出しは要らない）
        if o.wrote { vfs.pendingExport.insert(o.path) }
        guard vfs.pendingExport.contains(o.path), !vfs.fds.values.contains(where: { $0.path == o.path }) else { return }
        vfs.pendingExport.remove(o.path)
        exportShared(o.path)
    }
    func exportShared(_ path: String) {
        guard VM.exportEnabled, let net else { return }
        var rel: Substring? = nil
        for root in ["/storage/emulated/0/", "/sdcard/"] where path.hasPrefix(root) { rel = path.dropFirst(root.count) }
        guard let rel, !rel.isEmpty, !rel.hasPrefix("Android/") else { return }
        guard let data = vfs.files[path] else { return }
        var name = ""
        for b in rel.utf8 {
            if (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5a) || (b >= 0x61 && b <= 0x7a) || b == 0x2e || b == 0x2d || b == 0x5f { name.append(Character(Unicode.Scalar(b))) }
            else { let h = Array("0123456789ABCDEF"); name += "%" + String(h[Int(b >> 4)]) + String(h[Int(b & 15)]) }
        }
        let (code, msg) = net("export?name=" + name, data)
        if code == 200 { log("iPad へ書き出しました: DexVM ダウンロード/\(rel)（\(data.count) バイト）") }
        else { log("iPad へ書き出せませんでした: \(rel): \(code) \(String(decoding: msg, as: UTF8.self))") }
    }
}
