// Bionic.swift — Android の libc（bionic）・libm・libdl・liblog の代わりを Swift で書く

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif

@inline(__always) func cLog(_ x: Double) -> Double { log(x) }

/// 開いている FILE（ゲストの番地 → 中身）
final class GuestFile {
    var fd: Int32
    var line: [UInt8] = []
    var eof = false, err = false
    var unget: [UInt8] = []
    init(fd: Int32) { self.fd = fd }
}

#if os(WASI)
/// WASI の vsnprintf は va_list を生のポインタで受ける
@inline(__always) func vaArg(_ p: CVaListPointer) -> UnsafeMutableRawPointer { unsafeBitCast(p, to: UnsafeMutableRawPointer.self) }
#else
@inline(__always) func vaArg(_ p: CVaListPointer) -> CVaListPointer { p }
#endif

extension NativeRuntime {
    func fmtC(_ spec: String, _ v: CVarArg) -> [UInt8] {
        var buf = [CChar](repeating: 0, count: 512)
        let n = withVaList([v]) { vsnprintf(&buf, 512, spec, vaArg($0)) }
        if n >= 512 {
            buf = [CChar](repeating: 0, count: Int(n) + 1)
            _ = withVaList([v]) { vsnprintf(&buf, Int(n) + 1, spec, vaArg($0)) }
        }
        return buf.prefix(Int(max(n, 0))).map { UInt8(bitPattern: $0) }
    }

    /// printf の書式を読む
    func format(_ fmtAddr: UInt64, _ args: inout GuestArgs) throws -> [UInt8] {
        let f = try mem.cbytes(fmtAddr)
        var out: [UInt8] = []
        var i = 0
        while i < f.count {
            let ch = f[i]
            if ch != 37 { out.append(ch); i += 1; continue } // %
            i += 1
            if i >= f.count { break }
            if f[i] == 37 { out.append(37); i += 1; continue }
            var flags = ""
            while i < f.count, "-+ #0'".utf8.contains(f[i]) { if f[i] != 39 { flags.append(Character(UnicodeScalar(f[i]))) }; i += 1 }
            var width = ""
            if i < f.count, f[i] == 42 { let w = Int32(truncatingIfNeeded: try args.gp()); width = String(w); i += 1 }
            else { while i < f.count, f[i] >= 48 && f[i] <= 57 { width.append(Character(UnicodeScalar(f[i]))); i += 1 } }
            var prec: String? = nil
            if i < f.count, f[i] == 46 {
                i += 1
                if i < f.count, f[i] == 42 { let p = Int32(truncatingIfNeeded: try args.gp()); prec = p < 0 ? nil : String(p); i += 1 }
                else { var p = ""; while i < f.count, f[i] >= 48 && f[i] <= 57 { p.append(Character(UnicodeScalar(f[i]))); i += 1 }; prec = p.isEmpty ? "0" : p }
            }
            var len = ""
            while i < f.count, "hlLqjzt".utf8.contains(f[i]) { len.append(Character(UnicodeScalar(f[i]))); i += 1 }
            guard i < f.count else { break }
            let conv = f[i]; i += 1
            let spec0 = "%" + flags + width + (prec.map { "." + $0 } ?? "")
            switch conv {
            case 100, 105: // d i
                let raw = try args.gp()
                let v: Int64
                switch len { case "hh": v = Int64(Int8(truncatingIfNeeded: raw)); case "h": v = Int64(Int16(truncatingIfNeeded: raw)); case "": v = Int64(Int32(truncatingIfNeeded: raw)); default: v = Int64(bitPattern: raw) }
                out += fmtC(spec0 + "lld", v)
            case 117, 120, 88, 111: // u x X o
                let raw = try args.gp()
                let v: UInt64
                switch len { case "hh": v = raw & 0xff; case "h": v = raw & 0xffff; case "": v = raw & 0xffff_ffff; default: v = raw }
                out += fmtC(spec0 + "ll" + String(UnicodeScalar(conv)), v)
            case 99: // c
                out += fmtC(spec0 + "c", Int32(truncatingIfNeeded: try args.gp()))
            case 115: // s
                let a = try args.gp()
                var s: [UInt8]
                if a == 0 { s = Array("(null)".utf8) }
                else if len == "l" { // wchar_t*（4 バイト）
                    s = []; var p = a
                    while true { let c = try mem.r32(p); if c == 0 { break }; s += Array(String(UnicodeScalar(c).map { Character($0) } ?? "?").utf8); p += 4 }
                } else if let p = prec, let n = Int(p) {
                    s = []; var q = a
                    while s.count < n { let b = try mem.r8(q); if b == 0 { break }; s.append(b); q += 1 }
                } else { s = try mem.cbytes(a) }
                let w = Int(width) ?? 0
                if s.count < w { let pad = [UInt8](repeating: 32, count: w - s.count); s = flags.contains("-") ? s + pad : pad + s }
                out += s
            case 112: // p
                out += fmtC("%" + flags + width + "llx", try args.gp()).withPrefix0x()
            case 102, 70, 101, 69, 103, 71, 97, 65: // f F e E g G a A
                let d = try args.fp()
                out += fmtC(spec0 + String(UnicodeScalar(conv)), d)
            case 110: // n
                let a = try args.gp()
                try mem.w32(a, UInt32(truncatingIfNeeded: out.count))
            case 109: // m（strerror(errno)）
                out += Array(strerrorText(Int32(truncatingIfNeeded: (try? mem.r32(errnoAddr)) ?? 0)).utf8)
            default:
                out.append(37); out.append(conv)
            }
        }
        return out
    }

    func strerrorText(_ e: Int32) -> String {
        switch e {
        case 0: return "Success"
        case 1: return "Operation not permitted"
        case 2: return "No such file or directory"
        case 9: return "Bad file descriptor"
        case 11: return "Try again"
        case 12: return "Out of memory"
        case 13: return "Permission denied"
        case 17: return "File exists"
        case 20: return "Not a directory"
        case 21: return "Is a directory"
        case 22: return "Invalid argument"
        case 38: return "Function not implemented"
        default: return "Unknown error \(e)"
        }
    }

    var errnoAddr: UInt64 { dataAddr("__dexvm_errno", size: 8) }
    func setErrno(_ e: Int32) { try? mem.w32(errnoAddr, UInt32(bitPattern: e)) }
    func fail(_ c: Arm64, _ e: Int32) { setErrno(e); c.setX(0, UInt64(bitPattern: -1)) }

    // MARK: ファイル
    func writeFd(_ fd: Int32, _ bytes: [UInt8]) -> Int {
        if fd == 1 || fd == 2 {
            logOut(fd, bytes); return bytes.count
        }
        guard var o = vm.vfs.fds[fd], o.write else { return -9 }
        if o.append { o.pos = vm.vfs.files.size(o.path) ?? 0 }
        let end = o.pos + bytes.count
        vm.vfs.files.pwrite(o.path, o.pos, bytes)
        o.wrote = true
        vm.vfs.dirty = true
        o.pos = end
        vm.vfs.fds[fd] = o
        return bytes.count
    }
    func readFd(_ fd: Int32, _ n: Int) -> [UInt8]? {
        if fd == 0 { return [] }
        guard var o = vm.vfs.fds[fd] else { return nil }
        let r = vm.vfs.files.pread(o.path, o.pos, n) ?? []
        o.pos += r.count
        vm.vfs.fds[fd] = o
        return r
    }
    func logOut(_ fd: Int32, _ bytes: [UInt8]) {
        let f = fd == 1 ? stdoutBuf : stderrBuf
        f.line += bytes
        while let nl = f.line.firstIndex(of: 10) {
            log((fd == 1 ? "" : "stderr: ") + String(decoding: f.line[..<nl], as: UTF8.self))
            f.line.removeSubrange(...nl)
        }
    }
    var stdoutBuf: GuestFile { fileFor(stdoutAddr)! }
    var stderrBuf: GuestFile { fileFor(stdoutAddr + 152)! }
    var stdoutAddr: UInt64 { dataAddr("__sF", size: 152 * 3) + 152 }
    func fileFor(_ a: UInt64) -> GuestFile? {
        let sf = dataAddr("__sF", size: 152 * 3)
        if openFiles.isEmpty {
            openFiles[sf] = GuestFile(fd: 0); openFiles[sf + 152] = GuestFile(fd: 1); openFiles[sf + 304] = GuestFile(fd: 2)
        }
        return openFiles[a]
    }
    func openPath(_ path: String, _ flags: Int32) -> Int32 {
        let p = VFS.norm(path)
        let acc = flags & 3
        if flags & 0x4000 != 0 || vm.vfs.dirs.contains(p) {
            if !vm.vfs.dirs.contains(p) { return -2 }
            if acc != 0 { return -21 }
            let fd = vm.vfs.nextFd; vm.vfs.nextFd += 1
            vm.vfs.fds[fd] = VFS.Open(path: p, pos: 0, write: false, append: false)
            return fd
        }
        if !vm.vfs.files.has(p) {
            if flags & 0x40 == 0 { return -2 }
            guard vm.vfs.dirs.contains(VFS.parent(p)) else { return -2 }
            vm.vfs.files[p] = []; vm.vfs.dirty = true
        } else if flags & 0xc0 == 0xc0 { return -17 }
        if flags & 0x200 != 0 && acc != 0 { vm.vfs.files[p] = []; vm.vfs.dirty = true }
        let fd = vm.vfs.nextFd; vm.vfs.nextFd += 1
        vm.vfs.fds[fd] = VFS.Open(path: p, pos: 0, write: acc != 0, append: flags & 0x400 != 0)
        return fd
    }
    func writeStat(_ p: String, _ at: UInt64) throws -> Bool {
        let isDir = vm.vfs.dirs.contains(p)
        guard isDir || vm.vfs.files.has(p) else { return false }
        try mem.fill(at, 0, 128)
        try mem.w64(at + 8, UInt64(truncatingIfNeeded: p.hashValue) & 0xffff_ffff)
        try mem.w32(at + 16, isDir ? 0o40771 : 0o100660)
        try mem.w32(at + 20, 1)
        try mem.w32(at + 24, UInt32(VM.appUid)); try mem.w32(at + 28, UInt32(VM.appUid))
        let size = UInt64(vm.vfs.files.size(p) ?? 4096)
        try mem.w64(at + 48, size)
        try mem.w32(at + 56, 4096)
        try mem.w64(at + 64, (size + 511) / 512)
        let t = UInt64((vm.vfs.mtime[p] ?? 0) / 1000)
        try mem.w64(at + 72, t); try mem.w64(at + 88, t); try mem.w64(at + 104, t)
        return true
    }

    // MARK: 登録
    func installBionic() {
        var s: [String: HostFn] = [:]
        func a(_ c: Arm64, _ i: Int) -> UInt64 { c.X(i) }
        func i32(_ c: Arm64, _ i: Int) -> Int32 { Int32(truncatingIfNeeded: c.X(i)) }
        func setI(_ c: Arm64, _ v: Int) { c.setX(0, UInt64(bitPattern: Int64(v))) }

        shimData["__stack_chk_guard"] = 8
        shimData["__sF"] = 152 * 3
        shimData["environ"] = 8
        shimData["__progname"] = 8
        shimData["optind"] = 4; shimData["optarg"] = 8; shimData["opterr"] = 4; shimData["optopt"] = 4
        shimData["_ctype_"] = 257
        shimData["_tolower_tab_"] = 258; shimData["_toupper_tab_"] = 258
        // stdin/stdout/stderr（FILE* の変数）
        for (k, n) in ["stdin", "stdout", "stderr"].enumerated() {
            s["\u{0}" + n] = nil
            shimData[n] = 8
            _ = k
        }

        // --- メモリ ---
        s["malloc"] = { rt, c in c.setX(0, rt.heap.alloc(Int(c.X(0)))) }
        s["calloc"] = { rt, c in
            let n = Int(c.X(0) &* c.X(1)); let p = rt.heap.alloc(n); try rt.mem.fill(p, 0, n); c.setX(0, p)
        }
        s["realloc"] = { rt, c in
            let old = c.X(0), n = Int(c.X(1))
            if old == 0 { c.setX(0, rt.heap.alloc(n)); return }
            if n == 0 { rt.heap.free(old); c.setX(0, 0); return }
            let os = rt.heap.size(old)
            if n <= os && os <= 512 { c.setX(0, old); return }
            let p = rt.heap.alloc(n)
            try rt.mem.move(p, old, min(os, n)); rt.heap.free(old); c.setX(0, p)
        }
        s["free"] = { rt, c in rt.heap.free(c.X(0)) }
        s["memalign"] = { rt, c in c.setX(0, rt.heap.alloc(Int(c.X(1)), align: Int(c.X(0)))) }
        s["aligned_alloc"] = s["memalign"]
        s["posix_memalign"] = { rt, c in try rt.mem.w64(c.X(0), rt.heap.alloc(Int(c.X(2)), align: Int(c.X(1)))); c.setX(0, 0) }
        s["malloc_usable_size"] = { rt, c in c.setX(0, UInt64(rt.heap.size(c.X(0)))) }
        s["valloc"] = { rt, c in c.setX(0, rt.heap.alloc(Int(c.X(0)), align: 4096)) }
        for n in ["_Znwm", "_Znam", "_ZnwmRKSt9nothrow_t", "_ZnamRKSt9nothrow_t"] { s[n] = s["malloc"] }
        for n in ["_ZnwmSt11align_val_t", "_ZnamSt11align_val_t"] { s[n] = { rt, c in c.setX(0, rt.heap.alloc(Int(c.X(0)), align: Int(c.X(1)))) } }
        for n in ["_ZdlPv", "_ZdaPv", "_ZdlPvm", "_ZdaPvm", "_ZdlPvRKSt9nothrow_t", "_ZdaPvRKSt9nothrow_t", "_ZdlPvSt11align_val_t", "_ZdaPvSt11align_val_t", "_ZdlPvmSt11align_val_t"] { s[n] = s["free"] }
        s["mmap"] = { rt, c in
            let len = c.X(1), fd = i32(c, 4), off = Int(c.X(5))
            let p = c.X(0) != 0 && c.X(3) & 0x10 != 0 ? c.X(0) : rt.mem.reserve(len)
            if c.X(0) != 0 && c.X(3) & 0x10 != 0 { rt.mem.map(p, len) }
            if c.X(3) & 0x20 == 0, fd >= 0, let o = rt.vm.vfs.fds[fd], let d = rt.vm.vfs.files[o.path], off < d.count {
                let n = min(Int(len), d.count - off)
                try d.withUnsafeBytes { try rt.mem.copyIn(p, $0.baseAddress! + off, n) }
            }
            c.setX(0, p)
        }
        s["mmap64"] = s["mmap"]
        s["munmap"] = { rt, c in rt.mem.release(c.X(0), c.X(1)); c.setX(0, 0) }
        for n in ["mprotect", "madvise", "msync", "mlock", "munlock", "prctl"] { s[n] = { _, c in c.setX(0, 0) } }

        // --- 文字列・メモリの操作 ---
        s["memcpy"] = { rt, c in try rt.mem.move(c.X(0), c.X(1), Int(c.X(2))) }
        s["memmove"] = s["memcpy"]
        s["__memcpy_chk"] = s["memcpy"]; s["__memmove_chk"] = s["memcpy"]
        s["memset"] = { rt, c in try rt.mem.fill(c.X(0), UInt8(truncatingIfNeeded: c.X(1)), Int(c.X(2))) }
        s["__memset_chk"] = s["memset"]
        s["bzero"] = { rt, c in try rt.mem.fill(c.X(0), 0, Int(c.X(1))) }
        s["memcmp"] = { rt, c in
            let n = Int(c.X(2)); let x = try rt.mem.read(c.X(0), n), y = try rt.mem.read(c.X(1), n)
            var r = 0
            for k in 0..<n where x[k] != y[k] { r = Int(x[k]) - Int(y[k]); break }
            setI(c, r)
        }
        s["bcmp"] = s["memcmp"]
        s["memchr"] = { rt, c in
            let p = c.X(0), v = UInt8(truncatingIfNeeded: c.X(1)), n = Int(c.X(2))
            for k in 0..<n where try rt.mem.r8(p + UInt64(k)) == v { c.setX(0, p + UInt64(k)); return }
            c.setX(0, 0)
        }
        s["memrchr"] = { rt, c in
            let p = c.X(0), v = UInt8(truncatingIfNeeded: c.X(1)), n = Int(c.X(2))
            for k in stride(from: n - 1, through: 0, by: -1) where try rt.mem.r8(p + UInt64(k)) == v { c.setX(0, p + UInt64(k)); return }
            c.setX(0, 0)
        }
        s["strlen"] = { rt, c in c.setX(0, UInt64(try rt.mem.strlen(c.X(0)))) }
        s["__strlen_chk"] = s["strlen"]
        s["strnlen"] = { rt, c in
            let p = c.X(0), n = Int(c.X(1)); var k = 0
            while k < n, try rt.mem.r8(p + UInt64(k)) != 0 { k += 1 }
            c.setX(0, UInt64(k))
        }
        s["strcmp"] = { rt, c in
            var p = c.X(0), q = c.X(1)
            while true {
                let x = try rt.mem.r8(p), y = try rt.mem.r8(q)
                if x != y || x == 0 { setI(c, Int(x) - Int(y)); return }
                p += 1; q += 1
            }
        }
        s["strncmp"] = { rt, c in
            var p = c.X(0), q = c.X(1), n = c.X(2)
            while n > 0 {
                let x = try rt.mem.r8(p), y = try rt.mem.r8(q)
                if x != y || x == 0 { setI(c, Int(x) - Int(y)); return }
                p += 1; q += 1; n -= 1
            }
            setI(c, 0)
        }
        func lower(_ b: UInt8) -> UInt8 { b >= 65 && b <= 90 ? b + 32 : b }
        s["strcasecmp"] = { rt, c in
            var p = c.X(0), q = c.X(1)
            while true {
                let x = lower(try rt.mem.r8(p)), y = lower(try rt.mem.r8(q))
                if x != y || x == 0 { setI(c, Int(x) - Int(y)); return }
                p += 1; q += 1
            }
        }
        s["strncasecmp"] = { rt, c in
            var p = c.X(0), q = c.X(1), n = c.X(2)
            while n > 0 {
                let x = lower(try rt.mem.r8(p)), y = lower(try rt.mem.r8(q))
                if x != y || x == 0 { setI(c, Int(x) - Int(y)); return }
                p += 1; q += 1; n -= 1
            }
            setI(c, 0)
        }
        s["strcoll"] = s["strcmp"]
        s["strcpy"] = { rt, c in let b = try rt.mem.cbytes(c.X(1)); try rt.mem.write(c.X(0), b + [0]) }
        s["__strcpy_chk"] = s["strcpy"]
        s["stpcpy"] = { rt, c in let b = try rt.mem.cbytes(c.X(1)); try rt.mem.write(c.X(0), b + [0]); c.setX(0, c.X(0) + UInt64(b.count)) }
        s["strncpy"] = { rt, c in
            let n = Int(c.X(2)); var b = try rt.mem.cbytes(c.X(1), max: n)
            if b.count < n { b += [UInt8](repeating: 0, count: n - b.count) }
            try rt.mem.write(c.X(0), b)
        }
        s["__strncpy_chk"] = s["strncpy"]; s["__strncpy_chk2"] = s["strncpy"]
        s["strlcpy"] = { rt, c in
            let src = try rt.mem.cbytes(c.X(1)), n = Int(c.X(2))
            if n > 0 { let k = min(src.count, n - 1); try rt.mem.write(c.X(0), Array(src[..<k]) + [0]) }
            c.setX(0, UInt64(src.count))
        }
        s["__strlcpy_chk"] = s["strlcpy"]
        s["strcat"] = { rt, c in let d = c.X(0); let l = try rt.mem.strlen(d); try rt.mem.write(d + UInt64(l), try rt.mem.cbytes(c.X(1)) + [0]) }
        s["__strcat_chk"] = s["strcat"]
        s["strncat"] = { rt, c in let d = c.X(0); let l = try rt.mem.strlen(d); try rt.mem.write(d + UInt64(l), try rt.mem.cbytes(c.X(1), max: Int(c.X(2))) + [0]) }
        s["__strncat_chk"] = s["strncat"]
        s["strlcat"] = { rt, c in
            let d = c.X(0), n = Int(c.X(2)); let l = try rt.mem.strlen(d); let src = try rt.mem.cbytes(c.X(1))
            if l < n - 1 { let k = min(src.count, n - 1 - l); try rt.mem.write(d + UInt64(l), Array(src[..<k]) + [0]) }
            c.setX(0, UInt64(l + src.count))
        }
        s["strchr"] = { rt, c in
            var p = c.X(0); let v = UInt8(truncatingIfNeeded: c.X(1))
            while true { let b = try rt.mem.r8(p); if b == v { c.setX(0, p); return }; if b == 0 { c.setX(0, 0); return }; p += 1 }
        }
        s["__strchr_chk"] = s["strchr"]
        s["strrchr"] = { rt, c in
            var p = c.X(0), r: UInt64 = 0; let v = UInt8(truncatingIfNeeded: c.X(1))
            while true { let b = try rt.mem.r8(p); if b == v { r = p }; if b == 0 { break }; p += 1 }
            c.setX(0, r)
        }
        s["__strrchr_chk"] = s["strrchr"]
        s["strstr"] = { rt, c in
            let h = try rt.mem.cbytes(c.X(0)), n = try rt.mem.cbytes(c.X(1))
            if n.isEmpty { c.setX(0, c.X(0)); return }
            if h.count >= n.count { for k in 0...(h.count - n.count) where Array(h[k..<(k + n.count)]) == n { c.setX(0, c.X(0) + UInt64(k)); return } }
            c.setX(0, 0)
        }
        s["strcasestr"] = { rt, c in
            let h = try rt.mem.cbytes(c.X(0)).map(lower), n = try rt.mem.cbytes(c.X(1)).map(lower)
            if n.isEmpty { c.setX(0, c.X(0)); return }
            if h.count >= n.count { for k in 0...(h.count - n.count) where Array(h[k..<(k + n.count)]) == n { c.setX(0, c.X(0) + UInt64(k)); return } }
            c.setX(0, 0)
        }
        s["strdup"] = { rt, c in let b = try rt.mem.cbytes(c.X(0)); let p = rt.heap.alloc(b.count + 1); try rt.mem.write(p, b + [0]); c.setX(0, p) }
        s["strndup"] = { rt, c in let b = try rt.mem.cbytes(c.X(0), max: Int(c.X(1))); let p = rt.heap.alloc(b.count + 1); try rt.mem.write(p, b + [0]); c.setX(0, p) }
        s["strspn"] = { rt, c in let x = try rt.mem.cbytes(c.X(0)), set = Set(try rt.mem.cbytes(c.X(1))); c.setX(0, UInt64(x.prefix { set.contains($0) }.count)) }
        s["strcspn"] = { rt, c in let x = try rt.mem.cbytes(c.X(0)), set = Set(try rt.mem.cbytes(c.X(1))); c.setX(0, UInt64(x.prefix { !set.contains($0) }.count)) }
        s["strpbrk"] = { rt, c in
            let x = try rt.mem.cbytes(c.X(0)), set = Set(try rt.mem.cbytes(c.X(1)))
            if let k = x.firstIndex(where: { set.contains($0) }) { c.setX(0, c.X(0) + UInt64(k)) } else { c.setX(0, 0) }
        }
        s["strtok_r"] = { rt, c in
            var p = c.X(0) != 0 ? c.X(0) : try rt.mem.r64(c.X(2))
            let set = Set(try rt.mem.cbytes(c.X(1)))
            if p == 0 { c.setX(0, 0); return }
            while true { let b = try rt.mem.r8(p); if b == 0 { try rt.mem.w64(c.X(2), 0); c.setX(0, 0); return }; if !set.contains(b) { break }; p += 1 }
            let start = p
            while true {
                let b = try rt.mem.r8(p)
                if b == 0 { try rt.mem.w64(c.X(2), 0); break }
                if set.contains(b) { try rt.mem.w8(p, 0); try rt.mem.w64(c.X(2), p + 1); break }
                p += 1
            }
            c.setX(0, start)
        }
        s["strtok"] = { rt, c in
            c.setX(2, rt.dataAddr("__strtok_save", size: 8)); try rt.shims["strtok_r"]!(rt, c)
        }
        s["strerror"] = { rt, c in c.setX(0, rt.newCString(rt.strerrorText(i32(c, 0)))) }
        s["strerror_r"] = { rt, c in
            let t = Array(rt.strerrorText(i32(c, 0)).utf8); let n = Int(c.X(2))
            if n > 0 { try rt.mem.write(c.X(1), Array(t.prefix(n - 1)) + [0]) }
            c.setX(0, 0)
        }
        s["__gnu_strerror_r"] = { rt, c in c.setX(0, rt.newCString(rt.strerrorText(i32(c, 0)))) }
        s["strsignal"] = { rt, c in c.setX(0, rt.newCString("Signal \(i32(c, 0))")) }

        // --- 数と文字 ---
        func parseInt(_ rt: NativeRuntime, _ c: Arm64, signed: Bool, bits: Int) throws {
            let p = c.X(0)
            let b = try rt.mem.cbytes(p, max: 128)
            var k = 0
            while k < b.count, b[k] == 32 || (b[k] >= 9 && b[k] <= 13) { k += 1 }
            var neg = false
            if k < b.count, b[k] == 45 || b[k] == 43 { neg = b[k] == 45; k += 1 }
            var base = Int(c.X(2))
            if (base == 0 || base == 16), k + 1 < b.count, b[k] == 48, b[k + 1] | 0x20 == 120 { k += 2; base = 16 }
            else if base == 0, k < b.count, b[k] == 48 { base = 8 }
            else if base == 0 { base = 10 }
            var v: UInt64 = 0, any = false, over = false
            while k < b.count {
                let ch = b[k]
                var d: Int
                if ch >= 48 && ch <= 57 { d = Int(ch) - 48 } else if ch | 0x20 >= 97 && ch | 0x20 <= 122 { d = Int(ch | 0x20) - 87 } else { break }
                if d >= base { break }
                let (m, o1) = v.multipliedReportingOverflow(by: UInt64(base)); let (n, o2) = m.addingReportingOverflow(UInt64(d))
                if o1 || o2 { over = true }
                v = n; any = true; k += 1
            }
            if c.X(1) != 0 { try rt.mem.w64(c.X(1), any ? p + UInt64(k) : p) }
            var r: UInt64
            if signed {
                let mx: UInt64 = bits == 64 ? UInt64(Int64.max) : UInt64(Int32.max)
                if over || (!neg && v > mx) || (neg && v > mx + 1) { rt.setErrno(34); r = neg ? (bits == 64 ? UInt64(bitPattern: Int64.min) : UInt64(bitPattern: Int64(Int32.min))) : mx }
                else { r = neg ? 0 &- v : v }
            } else {
                if over { rt.setErrno(34); r = UInt64.max } else { r = neg ? 0 &- v : v }
                if bits == 32 { r = r & 0xffff_ffff }
            }
            c.setX(0, r)
        }
        s["strtol"] = { rt, c in try parseInt(rt, c, signed: true, bits: 64) }
        s["strtoll"] = s["strtol"]; s["strtoimax"] = s["strtol"]; s["strtoll_l"] = s["strtol"]
        s["strtoul"] = { rt, c in try parseInt(rt, c, signed: false, bits: 64) }
        s["strtoull"] = s["strtoul"]; s["strtoumax"] = s["strtoul"]; s["strtoull_l"] = s["strtoul"]
        s["atoi"] = { rt, c in c.setX(1, 0); c.setX(2, 10); try parseInt(rt, c, signed: true, bits: 64); c.setX(0, c.X(0) & 0xffff_ffff) }
        s["atol"] = { rt, c in c.setX(1, 0); c.setX(2, 10); try parseInt(rt, c, signed: true, bits: 64) }
        s["atoll"] = s["atol"]
        func parseDouble(_ rt: NativeRuntime, _ c: Arm64) throws -> Double {
            let p = c.X(0)
            var b = try rt.mem.cbytes(p, max: 512)
            b.append(0)
            var endOff = 0
            let d: Double = b.withUnsafeBufferPointer { bp in
                var e: UnsafeMutablePointer<CChar>? = nil
                let base = UnsafeMutableRawPointer(mutating: bp.baseAddress!).assumingMemoryBound(to: CChar.self)
                let v = strtod(base, &e)
                endOff = e.map { $0 - base } ?? 0
                return v
            }
            if c.X(1) != 0 { try rt.mem.w64(c.X(1), p + UInt64(endOff)) }
            return d
        }
        s["strtod"] = { rt, c in c.setD(0, try parseDouble(rt, c)) }
        s["strtof"] = { rt, c in c.setS(0, Float(try parseDouble(rt, c))) }
        s["strtold"] = { rt, c in let d = try parseDouble(rt, c); c.setV(0, 0, 0); c.setD(0, d); rt.warnOnce("strtold は double の精度") }
        s["strtod_l"] = s["strtod"]; s["strtof_l"] = s["strtof"]
        s["atof"] = { rt, c in c.setX(1, 0); c.setD(0, try parseDouble(rt, c)) }
        for (n, f) in [("isalpha", { (x: Int32) in isalpha(x) }), ("isdigit", isdigit), ("isalnum", isalnum), ("isspace", isspace), ("isupper", isupper),
                       ("islower", islower), ("isxdigit", isxdigit), ("isprint", isprint), ("ispunct", ispunct), ("iscntrl", iscntrl), ("isgraph", isgraph),
                       ("isblank", isblank), ("toupper", toupper), ("tolower", tolower)] as [(String, (Int32) -> Int32)] {
            s[n] = { _, c in c.setX(0, UInt64(bitPattern: Int64(f(i32(c, 0))))) }
        }
        for (n, f) in [("iswalpha", { (x: Int32) -> Int32 in UnicodeScalar(UInt32(x)).map { $0.properties.isAlphabetic ? 1 : 0 } ?? 0 }),
                       ("iswspace", { x in UnicodeScalar(UInt32(x)).map { $0.properties.isWhitespace ? 1 : 0 } ?? 0 }),
                       ("iswdigit", { x in x >= 48 && x <= 57 ? 1 : 0 }),
                       ("iswupper", { x in UnicodeScalar(UInt32(x)).map { $0.properties.isUppercase ? 1 : 0 } ?? 0 }),
                       ("iswlower", { x in UnicodeScalar(UInt32(x)).map { $0.properties.isLowercase ? 1 : 0 } ?? 0 }),
                       ("iswalnum", { x in UnicodeScalar(UInt32(x)).map { $0.properties.isAlphabetic || $0.properties.numericType != nil ? 1 : 0 } ?? 0 }),
                       ("iswprint", { x in x >= 32 && x != 127 ? 1 : 0 }), ("iswcntrl", { x in x < 32 || x == 127 ? 1 : 0 }),
                       ("iswpunct", { x in x < 128 ? ispunct(x) : 0 }),
                       ("iswxdigit", { x in isxdigit(x) }), ("iswblank", { x in x == 32 || x == 9 ? 1 : 0 }), ("iswgraph", { x in x > 32 && x != 127 ? 1 : 0 }),
                       ("towupper", { x in Int32(bitPattern: UnicodeScalar(UInt32(x)).flatMap { String($0).uppercased().unicodeScalars.first?.value } ?? UInt32(x)) }),
                       ("towlower", { x in Int32(bitPattern: UnicodeScalar(UInt32(x)).flatMap { String($0).lowercased().unicodeScalars.first?.value } ?? UInt32(x)) })]
            as [(String, (Int32) -> Int32)] {
            s[n] = { _, c in c.setX(0, UInt64(bitPattern: Int64(f(i32(c, 0))))) }
            s[n + "_l"] = s[n]
        }
        for n in ["isalpha", "isdigit", "isalnum", "isspace", "isupper", "islower", "isxdigit", "isprint", "ispunct", "iscntrl", "isgraph", "isblank", "toupper", "tolower"] { s[n + "_l"] = s[n] }
        s["abs"] = { _, c in c.setX(0, UInt64(UInt32(bitPattern: abs(i32(c, 0))))) }
        s["labs"] = { _, c in c.setX(0, UInt64(bitPattern: abs(Int64(bitPattern: c.X(0))))) }
        s["llabs"] = s["labs"]; s["imaxabs"] = s["labs"]
        var seed: UInt64 = 1
        s["rand"] = { _, c in seed = seed &* 6364136223846793005 &+ 1442695040888963407; c.setX(0, (seed >> 33) & 0x7fff_ffff) }
        s["random"] = s["rand"]; s["lrand48"] = s["rand"]; s["arc4random"] = { _, c in c.setX(0, UInt64(UInt32.random(in: 0...UInt32.max))) }
        s["arc4random_uniform"] = { _, c in let n = UInt32(truncatingIfNeeded: c.X(0)); c.setX(0, n == 0 ? 0 : UInt64(UInt32.random(in: 0..<n))) }
        s["arc4random_buf"] = { rt, c in try rt.mem.write(c.X(0), (0..<Int(c.X(1))).map { _ in UInt8.random(in: 0...255) }) }
        s["srand"] = { _, c in seed = c.X(0) }; s["srandom"] = s["srand"]; s["srand48"] = s["srand"]
        s["drand48"] = { _, c in c.setD(0, Double.random(in: 0..<1)) }
        s["getrandom"] = { rt, c in try rt.mem.write(c.X(0), (0..<Int(c.X(1))).map { _ in UInt8.random(in: 0...255) }); c.setX(0, c.X(1)) }
        s["qsort"] = { rt, c in
            let base = c.X(0), n = Int(c.X(1)), sz = Int(c.X(2)), cmp = c.X(3)
            if n < 2 { return }
            var items = try (0..<n).map { try rt.mem.read(base + UInt64($0 * sz), sz) }
            let ta = rt.heap.alloc(sz), tb = rt.heap.alloc(sz)
            defer { rt.heap.free(ta); rt.heap.free(tb) }
            var err: Error? = nil
            items.sort { x, y in
                if err != nil { return false }
                do {
                    try rt.mem.write(ta, x); try rt.mem.write(tb, y)
                    return Int32(truncatingIfNeeded: try rt.call(cmp, [ta, tb]).x0) < 0
                } catch { err = error; return false }
            }
            if let e = err { throw e }
            for (k, it) in items.enumerated() { try rt.mem.write(base + UInt64(k * sz), it) }
        }
        s["bsearch"] = { rt, c in
            let key = c.X(0), base = c.X(1), n = Int(c.X(2)), sz = UInt64(c.X(3)), cmp = c.X(4)
            var lo = 0, hi = n - 1
            while lo <= hi {
                let mid = (lo + hi) / 2
                let r = Int32(truncatingIfNeeded: try rt.call(cmp, [key, base + UInt64(mid) * sz]).x0)
                if r == 0 { c.setX(0, base + UInt64(mid) * sz); return }
                if r < 0 { hi = mid - 1 } else { lo = mid + 1 }
            }
            c.setX(0, 0)
        }

        // --- 終わる・atexit・C++ ---
        s["abort"] = { rt, c in throw NativeStop(description: "ネイティブ部品が abort しました（\(rt.where_(c.X(30)))）") }
        s["exit"] = { _, c in throw NativeStop(description: "ネイティブ部品が exit(\(i32(c, 0))) しました") }
        s["_exit"] = s["exit"]; s["_Exit"] = s["exit"]
        s["__stack_chk_fail"] = { rt, c in throw NativeStop(description: "スタックが壊れました（\(rt.where_(c.X(30)))）") }
        s["__assert2"] = { rt, c in throw NativeStop(description: "assert に失敗: \(try rt.cstr(c.X(3)))（\(try rt.cstr(c.X(0))):\(c.X(1))）") }
        s["__assert"] = { rt, c in throw NativeStop(description: "assert に失敗: \(try rt.cstr(c.X(2)))（\(try rt.cstr(c.X(0))):\(c.X(1))）") }
        for n in ["__cxa_atexit", "atexit", "__cxa_finalize", "__register_atfork", "pthread_atfork", "__cxa_thread_atexit_impl", "__cxa_thread_atexit"] {
            s[n] = { _, c in c.setX(0, 0) }
        }
        s["__cxa_guard_acquire"] = { rt, c in c.setX(0, try rt.mem.r8(c.X(0)) == 0 ? 1 : 0) }
        s["__cxa_guard_release"] = { rt, c in try rt.mem.w8(c.X(0), 1) }
        s["__cxa_guard_abort"] = { _, _ in }
        s["__cxa_pure_virtual"] = { _, _ in throw NativeStop(description: "純粋仮想関数が呼ばれました") }
        s["__cxa_begin_catch"] = { _, c in c.setX(0, c.X(0) + 128) }
        s["__cxa_end_catch"] = { _, _ in }
        s["__cxa_allocate_exception"] = { rt, c in let p = rt.heap.alloc(Int(c.X(0)) + 128); try rt.mem.fill(p, 0, 128); c.setX(0, p + 128) }
        s["__cxa_free_exception"] = { rt, c in rt.heap.free(c.X(0) - 128) }
        s["__cxa_throw"] = { rt, c in throw NativeStop(description: "C++ の例外が投げられました（受け止めはまだ）: \(rt.where_(c.X(30)))") }
        s["__cxa_rethrow"] = s["__cxa_throw"]
        s["_ZSt9terminatev"] = { _, _ in throw NativeStop(description: "std::terminate") }

        // --- スレッド（今は 1 本ずつ動くので、鍵はいつも取れる） ---
        for n in ["pthread_mutex_init", "pthread_mutex_destroy", "pthread_mutex_lock", "pthread_mutex_unlock", "pthread_mutex_trylock",
                  "pthread_mutexattr_init", "pthread_mutexattr_settype", "pthread_mutexattr_destroy", "pthread_mutexattr_setpshared",
                  "pthread_cond_init", "pthread_cond_destroy", "pthread_cond_signal", "pthread_cond_broadcast",
                  "pthread_condattr_init", "pthread_condattr_setclock", "pthread_condattr_destroy",
                  "pthread_rwlock_init", "pthread_rwlock_destroy", "pthread_rwlock_rdlock", "pthread_rwlock_wrlock", "pthread_rwlock_unlock",
                  "pthread_rwlock_tryrdlock", "pthread_rwlock_trywrlock",
                  "pthread_attr_init", "pthread_attr_destroy", "pthread_attr_setstacksize", "pthread_attr_setdetachstate", "pthread_attr_setschedparam",
                  "pthread_attr_setschedpolicy", "pthread_attr_setguardsize", "pthread_attr_setscope", "pthread_detach", "pthread_setname_np",
                  "pthread_sigmask", "sigprocmask", "pthread_setschedparam", "sched_yield", "pthread_spin_init", "pthread_spin_lock", "pthread_spin_unlock",
                  "pthread_spin_destroy", "pthread_barrier_init", "pthread_kill", "setpriority", "sched_setaffinity", "pthread_getattr_np"] {
            s[n] = { _, c in c.setX(0, 0) }
        }
        s["pthread_cond_wait"] = { rt, c in rt.warnOnce("pthread_cond_wait: ほかのスレッドが無いので、すぐ戻ります"); c.setX(0, 0) }
        s["pthread_cond_timedwait"] = { _, c in c.setX(0, 110) } // ETIMEDOUT
        s["pthread_cond_timedwait_monotonic_np"] = s["pthread_cond_timedwait"]; s["pthread_cond_clockwait"] = s["pthread_cond_timedwait"]
        s["pthread_attr_getstack"] = { rt, c in try rt.mem.w64(c.X(1), rt.cpu().sp - (1 << 20)); try rt.mem.w64(c.X(2), 1 << 20); c.setX(0, 0) }
        s["pthread_attr_getstacksize"] = { rt, c in try rt.mem.w64(c.X(1), 1 << 20); c.setX(0, 0) }
        s["pthread_self"] = { rt, c in c.setX(0, rt.cpu().tpidr) }
        s["pthread_equal"] = { _, c in c.setX(0, c.X(0) == c.X(1) ? 1 : 0) }
        s["gettid"] = { rt, c in c.setX(0, rt.javaTid()) }
        s["pthread_gettid_np"] = s["gettid"]
        s["pthread_create"] = { rt, c in rt.warnOnce("pthread_create: ネイティブのスレッドはまだ作れません"); c.setX(0, 11) }
        s["pthread_join"] = { _, c in c.setX(0, 3) }
        s["pthread_once"] = { rt, c in
            let o = c.X(0)
            if try rt.mem.r32(o) == 0 { try rt.mem.w32(o, 1); try rt.call(c.X(1)) }
            c.setX(0, 0)
        }
        var keys: [UInt32: UInt64] = [:]
        var nextKey: UInt32 = 1
        s["pthread_key_create"] = { rt, c in try rt.mem.w32(c.X(0), nextKey); nextKey += 1; c.setX(0, 0) }
        s["pthread_key_delete"] = { _, c in keys[UInt32(truncatingIfNeeded: c.X(0))] = nil; c.setX(0, 0) }
        s["pthread_getspecific"] = { _, c in c.setX(0, keys[UInt32(truncatingIfNeeded: c.X(0))] ?? 0) }
        s["pthread_setspecific"] = { _, c in keys[UInt32(truncatingIfNeeded: c.X(0))] = c.X(1); c.setX(0, 0) }
        // emutls（thread_local。スレッドは 1 本ずつなので 1 つ）
        var emutls: [UInt64: UInt64] = [:]
        s["__emutls_get_address"] = { rt, c in
            let ctl = c.X(0)
            if let a = emutls[ctl] { c.setX(0, a); return }
            let size = Int(try rt.mem.r64(ctl)), align = Int(try rt.mem.r64(ctl + 8)), templ = try rt.mem.r64(ctl + 24)
            let a = rt.heap.alloc(size, align: max(align, 16))
            if templ != 0 { try rt.mem.move(a, templ, size) } else { try rt.mem.fill(a, 0, size) }
            emutls[ctl] = a; c.setX(0, a)
        }

        // --- 時間 ---
        s["time"] = { rt, c in let t = UInt64(time(nil)); if c.X(0) != 0 { try rt.mem.w64(c.X(0), t) }; c.setX(0, t) }
        s["gettimeofday"] = { rt, c in
            let ts = NativeClock.ts(realtime: true)
            if c.X(0) != 0 { try rt.mem.w64(c.X(0), UInt64(ts.0)); try rt.mem.w64(c.X(0) + 8, UInt64(ts.1 / 1000)) }
            c.setX(0, 0)
        }
        s["clock_gettime"] = { rt, c in
            let ts = NativeClock.ts(realtime: i32(c, 0) == 0)
            try rt.mem.w64(c.X(1), UInt64(ts.0)); try rt.mem.w64(c.X(1) + 8, UInt64(ts.1)); c.setX(0, 0)
        }
        s["clock_getres"] = { rt, c in if c.X(1) != 0 { try rt.mem.w64(c.X(1), 0); try rt.mem.w64(c.X(1) + 8, 1) }; c.setX(0, 0) }
        s["clock"] = { _, c in c.setX(0, UInt64(clock())) }
        for n in ["nanosleep", "usleep", "sleep", "clock_nanosleep"] { s[n] = { _, c in c.setX(0, 0) } }
        func tmOut(_ rt: NativeRuntime, _ t: tm, _ at: UInt64) throws {
            let v: [Int32] = [t.tm_sec, t.tm_min, t.tm_hour, t.tm_mday, t.tm_mon, t.tm_year, t.tm_wday, t.tm_yday, t.tm_isdst]
            for (k, x) in v.enumerated() { try rt.mem.w32(at + UInt64(k * 4), UInt32(bitPattern: x)) }
            try rt.mem.w64(at + 40, UInt64(bitPattern: Int64(t.tm_gmtoff)))
            try rt.mem.w64(at + 48, 0)
        }
        func tmIn(_ rt: NativeRuntime, _ at: UInt64) throws -> tm {
            var t = tm()
            let v = try (0..<9).map { Int32(bitPattern: try rt.mem.r32(at + UInt64($0 * 4))) }
            t.tm_sec = v[0]; t.tm_min = v[1]; t.tm_hour = v[2]; t.tm_mday = v[3]; t.tm_mon = v[4]; t.tm_year = v[5]; t.tm_wday = v[6]; t.tm_yday = v[7]; t.tm_isdst = v[8]
            return t
        }
        s["localtime_r"] = { rt, c in var t = time_t(Int64(bitPattern: try rt.mem.r64(c.X(0)))); var r = tm(); localtime_r(&t, &r); try tmOut(rt, r, c.X(1)); c.setX(0, c.X(1)) }
        s["gmtime_r"] = { rt, c in var t = time_t(Int64(bitPattern: try rt.mem.r64(c.X(0)))); var r = tm(); gmtime_r(&t, &r); try tmOut(rt, r, c.X(1)); c.setX(0, c.X(1)) }
        s["localtime"] = { rt, c in c.setX(1, rt.dataAddr("__tm_buf", size: 64)); try rt.shims["localtime_r"]!(rt, c) }
        s["gmtime"] = { rt, c in c.setX(1, rt.dataAddr("__tm_buf", size: 64)); try rt.shims["gmtime_r"]!(rt, c) }
        s["mktime"] = { rt, c in var t = try tmIn(rt, c.X(0)); let r = mktime(&t); try tmOut(rt, t, c.X(0)); c.setX(0, UInt64(bitPattern: Int64(r))) }
        s["timegm"] = { rt, c in var t = try tmIn(rt, c.X(0)); c.setX(0, UInt64(bitPattern: Int64(timegm(&t)))) }
        s["strftime"] = { rt, c in
            var t = try tmIn(rt, c.X(3)); let f = try rt.mem.cbytes(c.X(2)).map { CChar(bitPattern: $0) } + [0]
            var buf = [CChar](repeating: 0, count: max(Int(c.X(1)), 1))
            let n = strftime(&buf, buf.count, f, &t)
            try rt.mem.write(c.X(0), buf.prefix(n).map { UInt8(bitPattern: $0) } + [0]); c.setX(0, UInt64(n))
        }
        s["strftime_l"] = s["strftime"]
        s["tzset"] = { _, _ in }

        // --- 環境 ---
        var env: [String: String] = ["PATH": "/system/bin", "ANDROID_DATA": "/data", "ANDROID_ROOT": "/system", "TMPDIR": "/data/local/tmp"]
        s["getenv"] = { rt, c in
            let k = try rt.cstr(c.X(0))
            c.setX(0, env[k].map { rt.dataAddr("__env_" + k + "=" + $0, size: 0) == 0 ? 0 : rt.envString(k, $0) } ?? 0)
        }
        s["secure_getenv"] = s["getenv"]
        s["setenv"] = { rt, c in env[try rt.cstr(c.X(0))] = try rt.cstr(c.X(1)); c.setX(0, 0) }
        s["unsetenv"] = { rt, c in env[try rt.cstr(c.X(0))] = nil; c.setX(0, 0) }
        s["getpid"] = { _, c in c.setX(0, 4242) }   // Java の Process.myPid と同じ
        s["getppid"] = { _, c in c.setX(0, 1) }
        for n in ["getuid", "geteuid", "getgid", "getegid"] { s[n] = { _, c in c.setX(0, 10100) } }   // Java の Os.getuid と同じ
        s["sysconf"] = { _, c in
            switch i32(c, 0) {
            case 39, 40: c.setX(0, 4096)            // ページの大きさ
            case 83, 84, 96, 97: c.setX(0, 4)       // CPU の数
            case 2: c.setX(0, 100)                  // CLK_TCK
            case 4: c.setX(0, 1024)                 // OPEN_MAX
            case 85: c.setX(0, 1 << 20)             // PHYS_PAGES
            default: c.setX(0, UInt64(bitPattern: -1))
            }
        }
        s["getpagesize"] = { _, c in c.setX(0, 4096) }
        s["get_nprocs"] = { _, c in c.setX(0, 4) }; s["get_nprocs_conf"] = s["get_nprocs"]
        s["getauxval"] = { _, c in
            switch c.X(0) { case 6: c.setX(0, 4096); case 16: c.setX(0, 0xff); case 26: c.setX(0, 0); default: c.setX(0, 0) }
        }
        s["android_get_device_api_level"] = { _, c in c.setX(0, 36) }
        s["android_get_application_target_sdk_version"] = s["android_get_device_api_level"]
        s["__system_property_get"] = { rt, c in
            let k = try rt.cstr(c.X(0))
            let props = ["ro.build.version.sdk": "36", "ro.build.version.release": "17", "ro.product.cpu.abi": "arm64-v8a",
                         "ro.product.cpu.abilist": "arm64-v8a", "ro.product.model": "DexVM", "ro.product.manufacturer": "DexVM",
                         "ro.hardware": "dexvm", "ro.debuggable": "0", "ro.kernel.qemu": "0"]
            let v = Array((props[k] ?? "").utf8)
            try rt.mem.write(c.X(1), v + [0]); c.setX(0, UInt64(v.count))
        }
        s["__system_property_find"] = { _, c in c.setX(0, 0) }
        s["uname"] = { rt, c in
            let a = c.X(0); try rt.mem.fill(a, 0, 65 * 6)
            for (k, v) in ["Linux", "localhost", "6.1.0-dexvm", "#1 SMP PREEMPT", "aarch64", "localdomain"].enumerated() { try rt.mem.write(a + UInt64(k * 65), Array(v.utf8)) }
            c.setX(0, 0)
        }
        s["setlocale"] = { rt, c in c.setX(0, rt.dataString("C")) }
        s["newlocale"] = { _, c in c.setX(0, 0x1c) }
        s["duplocale"] = s["newlocale"]; s["uselocale"] = s["newlocale"]
        s["freelocale"] = { _, _ in }
        s["localeconv"] = { rt, c in
            let a = rt.dataAddr("__lconv", size: 96)
            if try rt.mem.r64(a) == 0 { try rt.mem.w64(a, rt.dataString(".")); for k in 1..<10 { try rt.mem.w64(a + UInt64(k * 8), rt.dataString("")) } }
            c.setX(0, a)
        }
        s["__ctype_get_mb_cur_max"] = { _, c in c.setX(0, 4) }
        s["mbrtowc"] = { rt, c in // UTF-8 を 1 文字
            let p = c.X(1), n = Int(c.X(2))
            if p == 0 { c.setX(0, 0); return }
            let b0 = try rt.mem.r8(p)
            var len = 1, v = UInt32(b0)
            if b0 >= 0xf0 { len = 4; v = UInt32(b0 & 7) } else if b0 >= 0xe0 { len = 3; v = UInt32(b0 & 15) } else if b0 >= 0xc0 { len = 2; v = UInt32(b0 & 31) }
            if len > n { c.setX(0, UInt64(bitPattern: -2)); return }
            for k in 1..<len { v = v << 6 | UInt32(try rt.mem.r8(p + UInt64(k)) & 0x3f) }
            if c.X(0) != 0 { try rt.mem.w32(c.X(0), v) }
            c.setX(0, v == 0 ? 0 : UInt64(len))
        }
        s["wcrtomb"] = { rt, c in
            let v = UInt32(truncatingIfNeeded: c.X(1))
            let b = Array(String(UnicodeScalar(v).map { Character($0) } ?? "?").utf8)
            if c.X(0) != 0 { try rt.mem.write(c.X(0), b) }
            c.setX(0, UInt64(b.count))
        }
        s["btowc"] = { _, c in c.setX(0, c.X(0) < 128 ? c.X(0) : UInt64(bitPattern: -1)) }
        s["wctob"] = { _, c in c.setX(0, c.X(0) < 128 ? c.X(0) : UInt64(bitPattern: -1)) }
        s["mbsinit"] = { _, c in c.setX(0, 1) }
        s["wcslen"] = { rt, c in var n = 0; while try rt.mem.r32(c.X(0) + UInt64(n * 4)) != 0 { n += 1 }; c.setX(0, UInt64(n)) }

        // --- 入出力 ---
        s["write"] = { rt, c in
            let r = rt.writeFd(i32(c, 0), try rt.mem.read(c.X(1), Int(c.X(2))))
            if r < 0 { rt.fail(c, Int32(-r)) } else { setI(c, r) }
        }
        s["__write_chk"] = s["write"]
        s["read"] = { rt, c in
            guard let b = rt.readFd(i32(c, 0), Int(c.X(2))) else { rt.fail(c, 9); return }
            try rt.mem.write(c.X(1), b); setI(c, b.count)
        }
        s["__read_chk"] = s["read"]
        s["pread64"] = { rt, c in
            guard let o = rt.vm.vfs.fds[i32(c, 0)], let d = rt.vm.vfs.files.pread(o.path, Int(c.X(3)), Int(c.X(2))) else { rt.fail(c, 9); return }
            if !d.isEmpty { try rt.mem.write(c.X(1), d) }
            setI(c, d.count)
        }
        s["pread"] = s["pread64"]
        s["open"] = { rt, c in let fd = rt.openPath(try rt.cstr(c.X(0)), i32(c, 1)); if fd < 0 { rt.fail(c, -fd) } else { setI(c, Int(fd)) } }
        s["open64"] = s["open"]; s["__open_2"] = s["open"]
        s["openat"] = { rt, c in let fd = rt.openPath(try rt.cstr(c.X(1)), i32(c, 2)); if fd < 0 { rt.fail(c, -fd) } else { setI(c, Int(fd)) } }
        s["__openat_2"] = s["openat"]; s["openat64"] = s["openat"]
        s["close"] = { rt, c in let fd = i32(c, 0); if fd > 2, let o = rt.vm.vfs.fds.removeValue(forKey: fd) { rt.vm.closedFd(o) }; c.setX(0, 0) }
        s["lseek"] = { rt, c in
            let fd = i32(c, 0)
            guard var o = rt.vm.vfs.fds[fd] else { rt.fail(c, 9); return }
            let size = rt.vm.vfs.files.size(o.path) ?? 0
            let off = Int(Int64(bitPattern: c.X(1)))
            switch i32(c, 2) { case 0: o.pos = off; case 1: o.pos += off; default: o.pos = size + off }
            rt.vm.vfs.fds[fd] = o; setI(c, o.pos)
        }
        s["lseek64"] = s["lseek"]
        s["stat"] = { rt, c in if try rt.writeStat(VFS.norm(try rt.cstr(c.X(0))), c.X(1)) { c.setX(0, 0) } else { rt.fail(c, 2) } }
        s["lstat"] = s["stat"]; s["stat64"] = s["stat"]; s["lstat64"] = s["stat"]
        s["fstatat"] = { rt, c in if try rt.writeStat(VFS.norm(try rt.cstr(c.X(1))), c.X(2)) { c.setX(0, 0) } else { rt.fail(c, 2) } }
        s["fstatat64"] = s["fstatat"]
        s["fstat"] = { rt, c in
            let fd = i32(c, 0)
            if fd <= 2 { try rt.mem.fill(c.X(1), 0, 128); try rt.mem.w32(c.X(1) + 16, 0o20620); c.setX(0, 0); return }
            guard let o = rt.vm.vfs.fds[fd] else { rt.fail(c, 9); return }
            _ = try rt.writeStat(o.path, c.X(1)); c.setX(0, 0)
        }
        s["fstat64"] = s["fstat"]
        s["access"] = { rt, c in if rt.vm.vfs.exists(VFS.norm(try rt.cstr(c.X(0)))) { c.setX(0, 0) } else { rt.fail(c, 2) } }
        s["faccessat"] = { rt, c in if rt.vm.vfs.exists(VFS.norm(try rt.cstr(c.X(1)))) { c.setX(0, 0) } else { rt.fail(c, 2) } }
        s["mkdir"] = { rt, c in
            let p = VFS.norm(try rt.cstr(c.X(0)))
            if rt.vm.vfs.exists(p) { rt.fail(c, 17); return }
            guard rt.vm.vfs.dirs.contains(VFS.parent(p)) else { rt.fail(c, 2); return }
            rt.vm.vfs.dirs.insert(p); rt.vm.vfs.hostMkdir(p); rt.vm.vfs.dirty = true; c.setX(0, 0)
        }
        s["unlink"] = { rt, c in if rt.vm.vfs.files.removeValue(forKey: VFS.norm(try rt.cstr(c.X(0)))) != nil { rt.vm.vfs.dirty = true; c.setX(0, 0) } else { rt.fail(c, 2) } }
        s["remove"] = { rt, c in if rt.vm.vfs.remove(VFS.norm(try rt.cstr(c.X(0)))) { rt.vm.vfs.dirty = true; c.setX(0, 0) } else { rt.fail(c, 2) } }
        s["rmdir"] = s["remove"]
        s["rename"] = { rt, c in
            let a = VFS.norm(try rt.cstr(c.X(0))), b = VFS.norm(try rt.cstr(c.X(1)))
            if rt.vm.vfs.files.has(a) { rt.vm.vfs.files.move(a, b) }
            else if rt.vm.vfs.dirs.contains(a) { rt.vm.vfs.moveDir(a, b) }
            else { rt.fail(c, 2); return }
            rt.vm.vfs.dirty = true; c.setX(0, 0)
        }
        s["ftruncate"] = { rt, c in
            guard let o = rt.vm.vfs.fds[i32(c, 0)] else { rt.fail(c, 9); return }
            rt.vm.vfs.files.setSize(o.path, Int(c.X(1))); c.setX(0, 0)
        }
        s["ftruncate64"] = s["ftruncate"]
        s["getcwd"] = { rt, c in try rt.mem.write(c.X(0), Array("/".utf8) + [0]); c.setX(0, c.X(0)) }
        s["chdir"] = { _, c in c.setX(0, 0) }
        s["fsync"] = { rt, c in if let o = rt.vm.vfs.fds[i32(c, 0)] { rt.vm.vfs.files.flush(o.path) }; c.setX(0, 0) }
        s["fdatasync"] = s["fsync"]
        for n in ["chmod", "fchmod", "chown", "fchown", "utime", "utimes", "utimensat", "futimens", "flock", "fcntl", "ioctl", "umask", "sync", "fchmodat"] {
            s[n] = { _, c in c.setX(0, 0) }
        }
        s["isatty"] = { _, c in c.setX(0, 0) }
        s["readlink"] = { rt, c in rt.fail(c, 22) }
        s["realpath"] = { rt, c in
            let p = VFS.norm(try rt.cstr(c.X(0)))
            let out = c.X(1) != 0 ? c.X(1) : rt.heap.alloc(4096)
            try rt.mem.write(out, Array(p.utf8) + [0]); c.setX(0, out)
        }
        s["dup"] = { rt, c in
            guard let o = rt.vm.vfs.fds[i32(c, 0)] else { rt.fail(c, 9); return }
            let fd = rt.vm.vfs.nextFd; rt.vm.vfs.nextFd += 1; rt.vm.vfs.fds[fd] = o; setI(c, Int(fd))
        }
        s["dup2"] = { rt, c in if let o = rt.vm.vfs.fds[i32(c, 0)] { rt.vm.vfs.fds[i32(c, 1)] = o }; c.setX(0, c.X(1)) }
        s["pipe"] = { rt, c in rt.fail(c, 24) }; s["pipe2"] = s["pipe"]
        s["eventfd"] = { rt, c in rt.fail(c, 24) }
        s["poll"] = { _, c in c.setX(0, 0) }
        s["select"] = { _, c in c.setX(0, 0) }
        // ディレクトリ
        var dirs: [UInt64: (list: [String], pos: Int, path: String)] = [:]
        s["opendir"] = { rt, c in
            let p = VFS.norm(try rt.cstr(c.X(0)))
            guard let l = rt.vm.vfs.list(p) else { rt.fail(c, 2); c.setX(0, 0); return }
            let d = rt.heap.alloc(280 + 16); dirs[d] = ([".", ".."] + l, 0, p); c.setX(0, d)
        }
        s["fdopendir"] = { rt, c in
            guard let o = rt.vm.vfs.fds[i32(c, 0)], let l = rt.vm.vfs.list(o.path) else { rt.fail(c, 20); c.setX(0, 0); return }
            let d = rt.heap.alloc(280 + 16); dirs[d] = ([".", ".."] + l, 0, o.path); c.setX(0, d)
        }
        s["readdir"] = { rt, c in
            let d = c.X(0)
            guard var st = dirs[d], st.pos < st.list.count else { c.setX(0, 0); return }
            let n = st.list[st.pos]; st.pos += 1; dirs[d] = st
            let e = d + 16
            try rt.mem.fill(e, 0, 280)
            try rt.mem.w64(e, UInt64(st.pos)); try rt.mem.w64(e + 8, UInt64(st.pos)); try rt.mem.w16(e + 16, 280)
            let full = st.path == "/" ? "/" + n : st.path + "/" + n
            try rt.mem.w8(e + 18, (n == "." || n == ".." || rt.vm.vfs.dirs.contains(full)) ? 4 : 8)
            try rt.mem.write(e + 19, Array(n.utf8.prefix(255)) + [0])
            c.setX(0, e)
        }
        s["readdir64"] = s["readdir"]
        s["closedir"] = { rt, c in dirs[c.X(0)] = nil; rt.heap.free(c.X(0)); c.setX(0, 0) }
        s["rewinddir"] = { _, c in dirs[c.X(0)]?.pos = 0 }
        s["dirfd"] = { _, c in c.setX(0, 3) }

        // stdio（FILE）
        s["fopen"] = { rt, c in
            let mode = try rt.cstr(c.X(1))
            var fl: Int32 = 0
            if mode.hasPrefix("r") { fl = mode.contains("+") ? 2 : 0 }
            else if mode.hasPrefix("w") { fl = (mode.contains("+") ? 2 : 1) | 0x40 | 0x200 }
            else if mode.hasPrefix("a") { fl = (mode.contains("+") ? 2 : 1) | 0x40 | 0x400 }
            let fd = rt.openPath(try rt.cstr(c.X(0)), fl)
            if fd < 0 { rt.fail(c, -fd); c.setX(0, 0); return }
            let f = rt.heap.alloc(152); try rt.mem.fill(f, 0, 152)
            rt.openFiles[f] = GuestFile(fd: fd); c.setX(0, f)
        }
        s["fopen64"] = s["fopen"]
        s["fdopen"] = { rt, c in let f = rt.heap.alloc(152); try rt.mem.fill(f, 0, 152); rt.openFiles[f] = GuestFile(fd: i32(c, 0)); c.setX(0, f) }
        s["fclose"] = { rt, c in
            if let f = rt.fileFor(c.X(0)) { if f.fd > 2 { rt.vm.vfs.fds[f.fd] = nil; rt.openFiles[c.X(0)] = nil; rt.heap.free(c.X(0)) } }
            c.setX(0, 0)
        }
        s["fileno"] = { rt, c in setI(c, Int(rt.fileFor(c.X(0))?.fd ?? -1)) }
        s["fwrite"] = { rt, c in
            guard let f = rt.fileFor(c.X(3)) else { c.setX(0, 0); return }
            let n = Int(c.X(1) &* c.X(2))
            _ = rt.writeFd(f.fd, try rt.mem.read(c.X(0), n)); c.setX(0, c.X(1) == 0 ? 0 : c.X(2))
        }
        s["fread"] = { rt, c in
            guard let f = rt.fileFor(c.X(3)), c.X(1) > 0 else { c.setX(0, 0); return }
            let want = Int(c.X(1) &* c.X(2))
            var b = f.unget; f.unget = []
            if b.count < want { b += rt.readFd(f.fd, want - b.count) ?? [] }
            if b.count < want { f.eof = true }
            try rt.mem.write(c.X(0), b); c.setX(0, UInt64(b.count) / c.X(1))
        }
        s["fputs"] = { rt, c in if let f = rt.fileFor(c.X(1)) { _ = rt.writeFd(f.fd, try rt.mem.cbytes(c.X(0))) }; c.setX(0, 1) }
        s["fputc"] = { rt, c in if let f = rt.fileFor(c.X(1)) { _ = rt.writeFd(f.fd, [UInt8(truncatingIfNeeded: c.X(0))]) }; c.setX(0, c.X(0) & 0xff) }
        s["putc"] = s["fputc"]
        s["puts"] = { rt, c in _ = rt.writeFd(1, try rt.mem.cbytes(c.X(0)) + [10]); c.setX(0, 1) }
        s["putchar"] = { rt, c in _ = rt.writeFd(1, [UInt8(truncatingIfNeeded: c.X(0))]); c.setX(0, c.X(0) & 0xff) }
        s["fflush"] = { _, c in c.setX(0, 0) }
        s["fgetc"] = { rt, c in
            guard let f = rt.fileFor(c.X(0)) else { c.setX(0, UInt64(bitPattern: -1)); return }
            if let b = f.unget.popLast() { c.setX(0, UInt64(b)); return }
            if let b = rt.readFd(f.fd, 1), let x = b.first { c.setX(0, UInt64(x)) } else { f.eof = true; c.setX(0, UInt64(bitPattern: -1)) }
        }
        s["getc"] = s["fgetc"]
        s["ungetc"] = { rt, c in rt.fileFor(c.X(1))?.unget.append(UInt8(truncatingIfNeeded: c.X(0))); c.setX(0, c.X(0)) }
        s["fgets"] = { rt, c in
            guard let f = rt.fileFor(c.X(2)) else { c.setX(0, 0); return }
            let n = Int(c.X(1)); var out: [UInt8] = []
            while out.count < n - 1 {
                var b: UInt8
                if let u = f.unget.popLast() { b = u } else if let r = rt.readFd(f.fd, 1), let x = r.first { b = x } else { f.eof = true; break }
                out.append(b); if b == 10 { break }
            }
            if out.isEmpty { c.setX(0, 0); return }
            try rt.mem.write(c.X(0), out + [0]); c.setX(0, c.X(0))
        }
        s["feof"] = { rt, c in c.setX(0, rt.fileFor(c.X(0))?.eof == true ? 1 : 0) }
        s["ferror"] = { rt, c in c.setX(0, rt.fileFor(c.X(0))?.err == true ? 1 : 0) }
        s["clearerr"] = { rt, c in rt.fileFor(c.X(0))?.eof = false }
        s["fseek"] = { rt, c in
            guard let f = rt.fileFor(c.X(0)), var o = rt.vm.vfs.fds[f.fd] else { c.setX(0, UInt64(bitPattern: -1)); return }
            let off = Int(Int64(bitPattern: c.X(1)))
            switch i32(c, 2) { case 0: o.pos = off; case 1: o.pos += off; default: o.pos = (rt.vm.vfs.files.size(o.path) ?? 0) + off }
            rt.vm.vfs.fds[f.fd] = o; f.eof = false; f.unget = []; c.setX(0, 0)
        }
        s["fseeko"] = s["fseek"]; s["fseeko64"] = s["fseek"]
        s["ftell"] = { rt, c in
            guard let f = rt.fileFor(c.X(0)), let o = rt.vm.vfs.fds[f.fd] else { c.setX(0, UInt64(bitPattern: -1)); return }
            setI(c, o.pos - f.unget.count)
        }
        s["ftello"] = s["ftell"]; s["ftello64"] = s["ftell"]
        s["rewind"] = { rt, c in if let f = rt.fileFor(c.X(0)) { rt.vm.vfs.fds[f.fd]?.pos = 0; f.eof = false } }
        s["setvbuf"] = { _, c in c.setX(0, 0) }; s["setbuf"] = { _, _ in }
        s["tmpfile"] = { rt, c in
            let p = "/data/local/tmp/tmp\(Int.random(in: 0..<1_000_000))"
            rt.vm.vfs.mkdirs("/data/local/tmp")
            let fd = rt.openPath(p, 2 | 0x40)
            let f = rt.heap.alloc(152); try rt.mem.fill(f, 0, 152); rt.openFiles[f] = GuestFile(fd: fd); c.setX(0, f)
        }
        // printf の仲間
        s["printf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 1); let o = try rt.format(c.X(0), &g); _ = rt.writeFd(1, o); setI(c, o.count) }
        s["vprintf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(1)); let o = try rt.format(c.X(0), &g); _ = rt.writeFd(1, o); setI(c, o.count) }
        s["fprintf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 2); let o = try rt.format(c.X(1), &g); _ = rt.writeFd(rt.fileFor(c.X(0))?.fd ?? 2, o); setI(c, o.count) }
        s["vfprintf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(2)); let o = try rt.format(c.X(1), &g); _ = rt.writeFd(rt.fileFor(c.X(0))?.fd ?? 2, o); setI(c, o.count) }
        s["dprintf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 2); let o = try rt.format(c.X(1), &g); _ = rt.writeFd(i32(c, 0), o); setI(c, o.count) }
        s["vdprintf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(2)); let o = try rt.format(c.X(1), &g); _ = rt.writeFd(i32(c, 0), o); setI(c, o.count) }
        s["sprintf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 2); let o = try rt.format(c.X(1), &g); try rt.mem.write(c.X(0), o + [0]); setI(c, o.count) }
        s["vsprintf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(2)); let o = try rt.format(c.X(1), &g); try rt.mem.write(c.X(0), o + [0]); setI(c, o.count) }
        func snp(_ rt: NativeRuntime, _ c: Arm64, _ dst: UInt64, _ n: Int, _ o: [UInt8]) throws {
            if n > 0 { try rt.mem.write(dst, Array(o.prefix(n - 1)) + [0]) }
            setI(c, o.count)
        }
        s["snprintf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 3); let o = try rt.format(c.X(2), &g); try snp(rt, c, c.X(0), Int(c.X(1)), o) }
        s["vsnprintf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(3)); let o = try rt.format(c.X(2), &g); try snp(rt, c, c.X(0), Int(c.X(1)), o) }
        s["__sprintf_chk"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 4); let o = try rt.format(c.X(3), &g); try rt.mem.write(c.X(0), o + [0]); setI(c, o.count) }
        s["__vsprintf_chk"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(4)); let o = try rt.format(c.X(3), &g); try rt.mem.write(c.X(0), o + [0]); setI(c, o.count) }
        s["__snprintf_chk"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 5); let o = try rt.format(c.X(4), &g); try snp(rt, c, c.X(0), Int(c.X(1)), o) }
        s["__vsnprintf_chk"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(5)); let o = try rt.format(c.X(4), &g); try snp(rt, c, c.X(0), Int(c.X(1)), o) }
        s["asprintf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 2); let o = try rt.format(c.X(1), &g); let p = rt.heap.alloc(o.count + 1); try rt.mem.write(p, o + [0]); try rt.mem.w64(c.X(0), p); setI(c, o.count) }
        s["vasprintf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(2)); let o = try rt.format(c.X(1), &g); let p = rt.heap.alloc(o.count + 1); try rt.mem.write(p, o + [0]); try rt.mem.w64(c.X(0), p); setI(c, o.count) }
        s["sscanf"] = { rt, c in var g: GuestArgs = RegArgs(c, gr: 2); setI(c, try rt.scan(try rt.mem.cbytes(c.X(0)), c.X(1), &g)) }
        s["vsscanf"] = { rt, c in var g: GuestArgs = VaList(mem: rt.mem, at: c.X(2)); setI(c, try rt.scan(try rt.mem.cbytes(c.X(0)), c.X(1), &g)) }
        s["perror"] = { rt, c in rt.log("perror: \(try rt.cstr(c.X(0)))") }
        // liblog
        func logPrio(_ p: Int32) -> String { ["?", "V", "V", "D", "I", "W", "E", "F", "S"][Int(min(max(p, 0), 8))] }
        s["__android_log_write"] = { rt, c in rt.vm.log("[\(logPrio(i32(c, 0)))/\(try rt.cstr(c.X(1)))] \(try rt.cstr(c.X(2)))"); c.setX(0, 1) }
        s["__android_log_print"] = { rt, c in
            var g: GuestArgs = RegArgs(c, gr: 3)
            let o = try rt.format(c.X(2), &g)
            rt.vm.log("[\(logPrio(i32(c, 0)))/\(try rt.cstr(c.X(1)))] " + String(decoding: o, as: UTF8.self)); c.setX(0, 1)
        }
        s["__android_log_vprint"] = { rt, c in
            var g: GuestArgs = VaList(mem: rt.mem, at: c.X(3))
            let o = try rt.format(c.X(2), &g)
            rt.vm.log("[\(logPrio(i32(c, 0)))/\(try rt.cstr(c.X(1)))] " + String(decoding: o, as: UTF8.self)); c.setX(0, 1)
        }
        s["__android_log_buf_print"] = { rt, c in
            var g: GuestArgs = RegArgs(c, gr: 4)
            let o = try rt.format(c.X(3), &g)
            rt.vm.log("[\(logPrio(i32(c, 1)))/\(try rt.cstr(c.X(2)))] " + String(decoding: o, as: UTF8.self)); c.setX(0, 1)
        }
        s["__android_log_assert"] = { rt, c in
            var g: GuestArgs = RegArgs(c, gr: 3)
            let o = c.X(2) != 0 ? String(decoding: try rt.format(c.X(2), &g), as: UTF8.self) : ""
            throw NativeStop(description: "assert（\(try rt.cstr(c.X(1)))）: \(o)")
        }
        s["__android_log_is_loggable"] = { _, c in c.setX(0, 1) }
        s["__android_log_set_minimum_priority"] = { _, c in c.setX(0, 0) }
        s["android_set_abort_message"] = { rt, c in rt.log("abort の理由: \(try rt.cstr(c.X(0)))") }

        // --- シグナル（受けない） ---
        for n in ["signal", "sigaction", "sigemptyset", "sigfillset", "sigaddset", "sigdelset", "sigaltstack", "raise", "kill", "alarm", "setitimer", "sigsetjmp_dummy"] {
            s[n] = { _, c in c.setX(0, 0) }
        }
        // setjmp / longjmp（レジスタを保存・戻す）
        s["setjmp"] = { rt, c in try rt.saveJmp(c, c.X(0)); c.setX(0, 0) }
        s["_setjmp"] = s["setjmp"]; s["sigsetjmp"] = s["setjmp"]
        s["longjmp"] = { rt, c in try rt.loadJmp(c, c.X(0), c.X(1) == 0 ? 1 : c.X(1)) }
        s["_longjmp"] = s["longjmp"]; s["siglongjmp"] = s["longjmp"]

        // --- dl ---
        s["dlopen"] = { rt, c in
            let name = c.X(0) == 0 ? "" : try rt.cstr(c.X(0))
            if name.isEmpty { c.setX(0, 1); return }
            do {
                if let im = try rt.loadLibrary(name) { c.setX(0, im.base | 0) ; rt.dlHandles[im.base] = im } else { c.setX(0, 1) }
            } catch { rt.dlErr = "\(error)"; rt.log("dlopen(\(name)): \(error)"); c.setX(0, 0) }
        }
        s["android_dlopen_ext"] = s["dlopen"]
        s["dlsym"] = { rt, c in
            let name = try rt.cstr(c.X(1))
            if let im = rt.dlHandles[c.X(0)], let v = im.exports[name] { c.setX(0, v); return }
            if let v = rt.lookup(name) { c.setX(0, v) } else { rt.dlErr = "undefined symbol: \(name)"; c.setX(0, 0) }
        }
        s["dlvsym"] = s["dlsym"]
        s["dlclose"] = { _, c in c.setX(0, 0) }
        s["dlerror"] = { rt, c in if let e = rt.dlErr { rt.dlErr = nil; c.setX(0, rt.newCString(e)) } else { c.setX(0, 0) } }
        s["dladdr"] = { rt, c in
            let pc = c.X(0)
            for im in rt.images where pc >= im.base && pc < im.base + im.size {
                try rt.mem.w64(c.X(1), im.nameAddr); try rt.mem.w64(c.X(1) + 8, im.base); try rt.mem.w64(c.X(1) + 16, 0); try rt.mem.w64(c.X(1) + 24, 0)
                c.setX(0, 1); return
            }
            c.setX(0, 0)
        }
        s["dl_iterate_phdr"] = { rt, c in
            let cb = c.X(0), data = c.X(1)
            let info = rt.heap.alloc(64)
            defer { rt.heap.free(info) }
            for im in rt.images {
                try rt.mem.fill(info, 0, 64)
                try rt.mem.w64(info, im.base); try rt.mem.w64(info + 8, im.nameAddr); try rt.mem.w64(info + 16, im.phdr); try rt.mem.w16(info + 24, UInt16(im.phnum))
                let r = try rt.call(cb, [info, 64, data]).x0
                if r != 0 { c.setX(0, r); return }
            }
            c.setX(0, 0)
        }
        s["__cxa_demangle"] = { _, c in c.setX(0, 0) }

        // --- 数学（libm） ---
        let m1: [(String, (Double) -> Double)] = [("sin", sin), ("cos", cos), ("tan", tan), ("asin", asin), ("acos", acos), ("atan", atan),
            ("sinh", sinh), ("cosh", cosh), ("tanh", tanh), ("asinh", asinh), ("acosh", acosh), ("atanh", atanh), ("exp", exp), ("exp2", exp2), ("expm1", expm1),
            ("log", cLog), ("log10", log10), ("log2", log2), ("log1p", log1p), ("sqrt", { $0.squareRoot() }), ("cbrt", cbrt), ("fabs", { abs($0) }),
            ("floor", { $0.rounded(.down) }), ("ceil", { $0.rounded(.up) }), ("round", { $0.rounded(.toNearestOrAwayFromZero) }),
            ("trunc", { $0.rounded(.towardZero) }), ("rint", { $0.rounded(.toNearestOrEven) }), ("nearbyint", { $0.rounded(.toNearestOrEven) }),
            ("erf", erf), ("erfc", erfc), ("tgamma", tgamma), ("lgamma", lgamma), ("logb", logb)]
        for (n, f) in m1 {
            s[n] = { _, c in c.setD(0, f(c.D(0))) }
            s[n + "f"] = { _, c in c.setS(0, Float(f(Double(c.S(0))))) }
        }
        let m2: [(String, (Double, Double) -> Double)] = [("pow", pow), ("atan2", atan2), ("fmod", fmod), ("hypot", hypot), ("fmin", { Swift.min($0, $1) }),
            ("fmax", { Swift.max($0, $1) }), ("copysign", { Double(sign: $1.sign, exponentBitPattern: $0.exponentBitPattern, significandBitPattern: $0.significandBitPattern) }),
            ("remainder", remainder), ("fdim", fdim), ("nextafter", nextafter)]
        for (n, f) in m2 {
            s[n] = { _, c in c.setD(0, f(c.D(0), c.D(1))) }
            s[n + "f"] = { _, c in c.setS(0, Float(f(Double(c.S(0)), Double(c.S(1))))) }
        }
        s["fma"] = { _, c in c.setD(0, fma(c.D(0), c.D(1), c.D(2))) }
        s["fmaf"] = { _, c in c.setS(0, fmaf(c.S(0), c.S(1), c.S(2))) }
        s["ldexp"] = { _, c in c.setD(0, ldexp(c.D(0), i32(c, 0))) }
        s["ldexpf"] = { _, c in c.setS(0, Float(ldexp(Double(c.S(0)), i32(c, 0)))) }
        s["scalbn"] = s["ldexp"]; s["scalbnf"] = s["ldexpf"]
        s["frexp"] = { rt, c in var e: Int32 = 0; let r = frexp(c.D(0), &e); try rt.mem.w32(c.X(0), UInt32(bitPattern: e)); c.setD(0, r) }
        s["frexpf"] = { rt, c in var e: Int32 = 0; let r = frexp(Double(c.S(0)), &e); try rt.mem.w32(c.X(0), UInt32(bitPattern: e)); c.setS(0, Float(r)) }
        s["modf"] = { rt, c in let d = c.D(0); let ip = d.rounded(.towardZero); try rt.mem.w64(c.X(0), ip.bitPattern); c.setD(0, d - ip) }
        s["modff"] = { rt, c in let d = c.S(0); let ip = d.rounded(.towardZero); try rt.mem.w32(c.X(0), ip.bitPattern); c.setS(0, d - ip) }
        s["sincos"] = { rt, c in try rt.mem.w64(c.X(0), sin(c.D(0)).bitPattern); try rt.mem.w64(c.X(1), cos(c.D(0)).bitPattern) }
        s["sincosf"] = { rt, c in try rt.mem.w32(c.X(0), sinf(c.S(0)).bitPattern); try rt.mem.w32(c.X(1), cosf(c.S(0)).bitPattern) }
        s["lrint"] = { _, c in c.setX(0, UInt64(bitPattern: Int64(c.D(0).rounded(.toNearestOrEven)))) }
        s["lrintf"] = { _, c in c.setX(0, UInt64(bitPattern: Int64(c.S(0).rounded(.toNearestOrEven)))) }
        s["llrint"] = s["lrint"]; s["llrintf"] = s["lrintf"]
        s["lround"] = { _, c in c.setX(0, UInt64(bitPattern: Int64(c.D(0).rounded(.toNearestOrAwayFromZero)))) }
        s["lroundf"] = { _, c in c.setX(0, UInt64(bitPattern: Int64(c.S(0).rounded(.toNearestOrAwayFromZero)))) }
        s["llround"] = s["lround"]; s["llroundf"] = s["lroundf"]
        s["ilogb"] = { _, c in c.setX(0, UInt64(UInt32(bitPattern: Int32(ilogb(c.D(0)))))) }
        s["nan"] = { _, c in c.setD(0, .nan) }; s["nanf"] = { _, c in c.setS(0, .nan) }
        s["__isnan"] = { _, c in c.setX(0, c.D(0).isNaN ? 1 : 0) }; s["isnan"] = s["__isnan"]
        s["__isinf"] = { _, c in c.setX(0, c.D(0).isInfinite ? 1 : 0) }; s["isinf"] = s["__isinf"]
        s["__isfinite"] = { _, c in c.setX(0, c.D(0).isFinite ? 1 : 0) }

        shims = s
    }

    func envString(_ k: String, _ v: String) -> UInt64 { dataString(v) }
    /// 消えない文字列（同じ文字列は同じ場所）
    func dataString(_ v: String) -> UInt64 {
        if let a = constStrings[v] { return a }
        let a = newCString(v); constStrings[v] = a; return a
    }

    // setjmp: jmp_buf に x19〜x30・sp・d8〜d15 を保存（bionic の並びとは違うが、同じ係が読み書きするので困らない）
    func saveJmp(_ c: Arm64, _ buf: UInt64) throws {
        for k in 0..<12 { try mem.w64(buf + UInt64(k * 8), c.X(19 + k)) }
        try mem.w64(buf + 96, c.sp)
        for k in 0..<8 { try mem.w64(buf + 104 + UInt64(k * 8), c.vlo(8 + k)) }
    }
    func loadJmp(_ c: Arm64, _ buf: UInt64, _ v: UInt64) throws {
        for k in 0..<12 { c.setX(19 + k, try mem.r64(buf + UInt64(k * 8))) }
        c.sp = try mem.r64(buf + 96)
        for k in 0..<8 { c.setV(8 + k, try mem.r64(buf + 104 + UInt64(k * 8)), 0) }
        c.pc = c.X(30)   // setjmp の呼び出しの次へ
        c.setX(0, v)
    }

    /// sscanf（よく使う形だけ）
    func scan(_ input: [UInt8], _ fmtAddr: UInt64, _ args: inout GuestArgs) throws -> Int {
        let f = try mem.cbytes(fmtAddr)
        var i = 0, k = 0, n = 0
        func skipWS() { while k < input.count, input[k] == 32 || (input[k] >= 9 && input[k] <= 13) { k += 1 } }
        while i < f.count {
            let ch = f[i]
            if ch == 32 || (ch >= 9 && ch <= 13) { skipWS(); i += 1; continue }
            if ch != 37 { if k < input.count && input[k] == ch { k += 1; i += 1; continue } else { break } }
            i += 1
            var suppress = false
            if i < f.count, f[i] == 42 { suppress = true; i += 1 }
            var width = 0
            while i < f.count, f[i] >= 48 && f[i] <= 57 { width = width * 10 + Int(f[i] - 48); i += 1 }
            var len = ""
            while i < f.count, "hlLqjzt".utf8.contains(f[i]) { len.append(Character(UnicodeScalar(f[i]))); i += 1 }
            guard i < f.count else { break }
            let conv = f[i]; i += 1
            if conv != 99 && conv != 91 && conv != 110 { skipWS() }
            if k >= input.count && conv != 110 { return n == 0 ? -1 : n }
            let maxW = width == 0 ? Int.max : width
            switch conv {
            case 100, 105, 117, 120, 88, 111:
                var s = k
                if k < input.count, input[k] == 45 || input[k] == 43 { k += 1 }
                let base = conv == 120 || conv == 88 ? 16 : (conv == 111 ? 8 : 10)
                while k < input.count, k - s < maxW {
                    let c = input[k] | 0x20
                    let ok = (c >= 48 && c <= 57 && Int(c - 48) < base) || (base == 16 && c >= 97 && c <= 102)
                    if !ok { break }
                    k += 1
                }
                if k == s || (k == s + 1 && (input[s] == 45 || input[s] == 43)) { return n }
                let str = String(decoding: input[s..<k], as: UTF8.self)
                s = 0
                let v = Int64(str, radix: base) ?? Int64(bitPattern: UInt64(str, radix: base) ?? 0)
                if !suppress {
                    let a = try args.gp()
                    switch len { case "hh": try mem.w8(a, UInt8(truncatingIfNeeded: v)); case "h": try mem.w16(a, UInt16(truncatingIfNeeded: v))
                    case "": try mem.w32(a, UInt32(truncatingIfNeeded: v)); default: try mem.w64(a, UInt64(bitPattern: v)) }
                    n += 1
                }
            case 102, 101, 103, 69, 71, 70:
                let s = k
                while k < input.count, k - s < maxW, "0123456789+-.eEinfaINFA".utf8.contains(input[k]) { k += 1 }
                guard let d = Double(String(decoding: input[s..<k], as: UTF8.self)) else { return n }
                if !suppress {
                    let a = try args.gp()
                    if len == "l" || len == "L" { try mem.w64(a, d.bitPattern) } else { try mem.w32(a, Float(d).bitPattern) }
                    n += 1
                }
            case 115:
                let s = k
                while k < input.count, k - s < maxW, !(input[k] == 32 || (input[k] >= 9 && input[k] <= 13)) { k += 1 }
                if !suppress { try mem.write(try args.gp(), Array(input[s..<k]) + [0]); n += 1 }
            case 99:
                let w = width == 0 ? 1 : width
                guard k + w <= input.count else { return n }
                if !suppress { try mem.write(try args.gp(), Array(input[k..<(k + w)])); n += 1 }
                k += w
            case 110:
                if !suppress { try mem.w32(try args.gp(), UInt32(k)) }
            default: return n
            }
        }
        return n
    }
}

extension Array where Element == UInt8 {
    func withPrefix0x() -> [UInt8] { Array("0x".utf8) + self }
}
