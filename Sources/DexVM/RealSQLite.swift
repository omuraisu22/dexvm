// RealSQLite.swift — 本物の framework の android.database.sqlite の native（本物は android_database_SQLiteConnection.cpp と
// android_database_CursorWindow.cpp）。中の SQLite は本物（C の CSQLite）。ファイルはメモリ（memvfs.c）。
// 注意: このファイルで import Foundation をしないこと
import CSQLite

/// CursorWindow の中身（本物は共有メモリの表。ここでは 1 つのプロセスなので Swift の配列）
final class SWindow {
    enum V { case null, long(Int64), double(Double), string(String), blob([UInt8]) }
    let name: String
    let cap: Int
    var used = 0
    var numColumns = 0
    var rows: [[V]] = []
    init(_ n: String, _ c: Int) { name = n; cap = c > 0 ? c : 2 * 1024 * 1024 }
    func clear() { rows = []; used = 0; numColumns = 0 }
    static func size(_ v: V) -> Int {
        switch v {
        case .null, .long, .double: return 8
        case .string(let s): return s.utf8.count + 1
        case .blob(let b): return b.count
        }
    }
    /// 置けたら true（足りなければ false = 本物の「窓がいっぱい」）
    func put(_ v: V, _ row: Int, _ col: Int) -> Bool {
        guard row >= 0, row < rows.count, col >= 0, col < numColumns else { return false }
        let add = SWindow.size(v) - SWindow.size(rows[row][col])
        if used + add > cap { return false }
        used += add; rows[row][col] = v
        return true
    }
}

enum RealSQL {
    nonisolated(unsafe) static var dbs: [Int64: OpaquePointer] = [:]
    nonisolated(unsafe) static var stmts: [Int64: OpaquePointer] = [:]
    nonisolated(unsafe) static var windows: [Int64: SWindow] = [:]
    nonisolated(unsafe) static var next: Int64 = 1
    static func add(db d: OpaquePointer) -> Int64 { let h = next; next += 1; dbs[h] = d; return h }
}

/// "LOCALIZED"・"UNICODE" の並べ方（本物は ICU。ここでは大文字小文字を同じに見て、それでも同じなら文字のまま）
private func localizedCompare(_ ctx: UnsafeMutableRawPointer?, _ n1: Int32, _ p1: UnsafeRawPointer?, _ n2: Int32, _ p2: UnsafeRawPointer?) -> Int32 {
    let a = p1.map { UnsafeBufferPointer(start: $0.assumingMemoryBound(to: UInt8.self), count: Int(n1)) } ?? UnsafeBufferPointer(start: nil, count: 0)
    let b = p2.map { UnsafeBufferPointer(start: $0.assumingMemoryBound(to: UInt8.self), count: Int(n2)) } ?? UnsafeBufferPointer(start: nil, count: 0)
    func low(_ c: UInt8) -> UInt8 { c >= 0x41 && c <= 0x5a ? c + 32 : c }
    var i = 0
    while i < a.count && i < b.count {
        let x = low(a[i]), y = low(b[i])
        if x != y { return x < y ? -1 : 1 }
        i += 1
    }
    if a.count != b.count { return a.count < b.count ? -1 : 1 }
    i = 0
    while i < a.count { if a[i] != b[i] { return a[i] < b[i] ? -1 : 1 }; i += 1 }
    return 0
}

extension VM {
    func installRealSQLite() {
        let C = "Landroid/database/sqlite/SQLiteConnection;", W = "Landroid/database/CursorWindow;"
        func n(_ sig: String, _ f: @escaping NativeFn) { natives[C, default: [:]][sig] = f }
        func w(_ sig: String, _ f: @escaping NativeFn) { natives[W, default: [:]][sig] = f }

        /// 本物の throw_sqlite3_exception: 番号で例外のクラスを選ぶ
        func sqlThrow(_ vm: VM, _ d: OpaquePointer?, _ code: Int32, _ extra: String? = nil) throws -> JavaThrow {
            let ext = d.map { sqlite3_extended_errcode($0) } ?? code
            let rc = (d != nil ? ext : code) & 0xff
            let cls: String
            switch rc {
            case SQLITE_IOERR: cls = "SQLiteDiskIOException"
            case SQLITE_CORRUPT, SQLITE_NOTADB: cls = "SQLiteDatabaseCorruptException"
            case SQLITE_CONSTRAINT: cls = "SQLiteConstraintException"
            case SQLITE_ABORT: cls = "SQLiteAbortException"
            case SQLITE_DONE: cls = "SQLiteDoneException"
            case SQLITE_FULL: cls = "SQLiteFullException"
            case SQLITE_MISUSE: cls = "SQLiteMisuseException"
            case SQLITE_PERM: cls = "SQLiteAccessPermException"
            case SQLITE_BUSY, SQLITE_LOCKED: cls = "SQLiteDatabaseLockedException"
            case SQLITE_READONLY: cls = "SQLiteReadOnlyDatabaseException"
            case SQLITE_CANTOPEN: cls = "SQLiteCantOpenDatabaseException"
            case SQLITE_TOOBIG: cls = "SQLiteBlobTooBigException"
            case SQLITE_RANGE: cls = "SQLiteBindOrColumnIndexOutOfRangeException"
            case SQLITE_NOMEM: cls = "SQLiteOutOfMemoryException"
            case SQLITE_MISMATCH: cls = "SQLiteDatatypeMismatchException"
            default: cls = "SQLiteException"
            }
            var msg = d.map { String(cString: sqlite3_errmsg($0)) } ?? String(cString: sqlite3_errstr(code))
            msg += " (code \(d != nil ? ext : code))"
            if let e = extra { msg += ": " + e }
            if rc == SQLITE_INTERRUPT { return try vm.makeThrow("Landroid/os/OperationCanceledException;", msg) }
            return try vm.makeThrow("Landroid/database/sqlite/\(cls);", msg)
        }
        func db(_ vm: VM, _ a: Int, _ i: Int) throws -> OpaquePointer {
            guard let d = RealSQL.dbs[vm.aJ(a, i)] else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "database is closed") }
            return d
        }
        func st(_ vm: VM, _ a: Int, _ i: Int) throws -> OpaquePointer {
            guard let s = RealSQL.stmts[vm.aJ(a, i)] else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "statement is finalized") }
            return s
        }
        func text(_ p: UnsafePointer<UInt8>?, _ n: Int32) -> String {
            guard let p = p else { return "" }
            return String(decoding: UnsafeBufferPointer(start: p, count: Int(n)), as: UTF8.self)
        }
        func collators(_ d: OpaquePointer) {
            _ = sqlite3_create_collation_v2(d, "LOCALIZED", SQLITE_UTF8, nil, localizedCompare, nil)
            _ = sqlite3_create_collation_v2(d, "UNICODE", SQLITE_UTF8, nil, localizedCompare, nil)
        }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

        // (path, openFlags, label, enableTrace, enableProfile, lookasideSlotSize, lookasideSlotCount)
        n("nativeOpen(Ljava/lang/String;ILjava/lang/String;ZZII)J") { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let path = try vm.nnS(vm.aR(a, 0)).string
            let of = vm.aI(a, 1)
            // SQLiteDatabase: OPEN_READONLY = 1, CREATE_IF_NECESSARY = 0x10000000
            let flags: Int32 = (of & 0x10000000) != 0 ? (SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE)
                : ((of & 1) != 0 ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE)
            var p: OpaquePointer?
            let rc = sqlite3_open_v2(path, &p, flags, nil)
            guard rc == SQLITE_OK, let d = p else {
                let e = try sqlThrow(vm, p, rc, "Could not open database"); if let d = p { sqlite3_close(d) }; throw e
            }
            collators(d)
            sqlite3_busy_timeout(d, 2500)
            vm.ret(RealSQL.add(db: d))
        }
        n("nativeClose(JZ)V") { vm, a in
            if let d = RealSQL.dbs.removeValue(forKey: vm.aJ(a, 0)) { sqlite3_close_v2(d) }
        }
        n("nativeRegisterLocalizedCollators(JLjava/lang/String;)V") { vm, a in collators(try db(vm, a, 0)) }
        n("nativePrepareStatement(JLjava/lang/String;)J") { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let d = try db(vm, a, 0)
            let sql = try vm.nnS(vm.aR(a, 2)).string
            var s: OpaquePointer?
            let rc = sqlite3_prepare_v2(d, sql, -1, &s, nil)
            guard rc == SQLITE_OK else { throw try sqlThrow(vm, d, rc, ", while compiling: " + sql) }
            guard let s = s else { vm.ret(Int64(0)); return }
            let h = RealSQL.next; RealSQL.next += 1; RealSQL.stmts[h] = s
            vm.ret(h)
        }
        n("nativeFinalizeStatement(JJ)V") { vm, a in
            if let s = RealSQL.stmts.removeValue(forKey: vm.aJ(a, 2)) { sqlite3_finalize(s) }
        }
        n("nativeGetParameterCount(JJ)I") { vm, a in vm.ret(sqlite3_bind_parameter_count(try st(vm, a, 2))) }
        n("nativeIsReadOnly(JJ)Z") { vm, a in vm.ret(sqlite3_stmt_readonly(try st(vm, a, 2)) != 0) }
        n("nativeUpdatesTempOnly(JJ)Z") { vm, a in _ = try st(vm, a, 2); vm.ret(false) }
        n("nativeGetColumnCount(JJ)I") { vm, a in vm.ret(sqlite3_column_count(try st(vm, a, 2))) }
        n("nativeGetColumnName(JJI)Ljava/lang/String;") { vm, a in
            let s = try st(vm, a, 2)
            if let p = sqlite3_column_name(s, vm.aI(a, 4)) { vm.ret(String(cString: p)) } else { vm.ret(nil as VMObject?) }
        }
        func bindCheck(_ vm: VM, _ a: Int, _ rc: Int32) throws { if rc != SQLITE_OK { throw try sqlThrow(vm, try db(vm, a, 0), rc) } }
        n("nativeBindNull(JJI)V") { vm, a in try bindCheck(vm, a, sqlite3_bind_null(try st(vm, a, 2), vm.aI(a, 4))) }
        n("nativeBindLong(JJIJ)V") { vm, a in try bindCheck(vm, a, sqlite3_bind_int64(try st(vm, a, 2), vm.aI(a, 4), vm.aJ(a, 5))) }
        n("nativeBindDouble(JJID)V") { vm, a in try bindCheck(vm, a, sqlite3_bind_double(try st(vm, a, 2), vm.aI(a, 4), vm.aD(a, 5))) }
        n("nativeBindString(JJILjava/lang/String;)V") { vm, a in
            let s = try st(vm, a, 2)
            let bytes = Array(try vm.nnS(vm.aR(a, 5)).string.utf8)
            let rc = bytes.withUnsafeBufferPointer { b in
                sqlite3_bind_text(s, vm.aI(a, 4), UnsafeRawPointer(b.baseAddress ?? UnsafePointer(bitPattern: 1)!).assumingMemoryBound(to: CChar.self),
                                  Int32(b.count), transient)
            }
            try bindCheck(vm, a, rc)
        }
        n("nativeBindBlob(JJI[B)V") { vm, a in
            let s = try st(vm, a, 2)
            guard let arr = vm.aR(a, 5) as? VMArray else { try bindCheck(vm, a, sqlite3_bind_null(s, vm.aI(a, 4))); return }
            let bytes = arr.p.map { UInt8(truncatingIfNeeded: $0) }
            let rc = bytes.withUnsafeBufferPointer { b in
                sqlite3_bind_blob(s, vm.aI(a, 4), b.baseAddress.map { UnsafeRawPointer($0) } ?? UnsafeRawPointer(bitPattern: 1)!, Int32(b.count), transient)
            }
            try bindCheck(vm, a, rc)
        }
        n("nativeResetStatementAndClearBindings(JJ)V") { vm, a in
            let s = try st(vm, a, 2)
            sqlite3_reset(s); sqlite3_clear_bindings(s)
        }

        /// 本物の executeNonQuery: 行が返る文はだめ（PRAGMA は最後まで回す）
        func nonQuery(_ vm: VM, _ d: OpaquePointer, _ s: OpaquePointer, _ pragma: Bool) throws -> Int32 {
            dexvm_sqlite_set_time(vm.currentMillis())
            var rc = sqlite3_step(s)
            if pragma { while rc == SQLITE_ROW { rc = sqlite3_step(s) } }
            if rc == SQLITE_ROW {
                throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;",
                                       "Queries can be performed using SQLiteDatabase query or rawQuery methods only.")
            }
            if rc != SQLITE_DONE { throw try sqlThrow(vm, d, rc) }
            return rc
        }
        /// 本物の executeOneRowQuery
        func oneRow(_ vm: VM, _ d: OpaquePointer, _ s: OpaquePointer) throws {
            dexvm_sqlite_set_time(vm.currentMillis())
            let rc = sqlite3_step(s)
            if rc != SQLITE_ROW { throw try sqlThrow(vm, d, rc) }
        }
        n("nativeExecute(JJZ)V") { vm, a in _ = try nonQuery(vm, try db(vm, a, 0), try st(vm, a, 2), vm.aI(a, 4) != 0) }
        n("nativeExecuteForChangedRowCount(JJ)I") { vm, a in
            let d = try db(vm, a, 0)
            _ = try nonQuery(vm, d, try st(vm, a, 2), false)
            vm.ret(sqlite3_changes(d))
        }
        n("nativeExecuteForLastInsertedRowId(JJ)J") { vm, a in
            let d = try db(vm, a, 0)
            _ = try nonQuery(vm, d, try st(vm, a, 2), false)
            vm.ret(sqlite3_changes(d) > 0 ? sqlite3_last_insert_rowid(d) : Int64(-1))
        }
        n("nativeExecuteForLong(JJ)J") { vm, a in
            let d = try db(vm, a, 0), s = try st(vm, a, 2)
            try oneRow(vm, d, s)
            vm.ret(sqlite3_column_count(s) >= 1 ? sqlite3_column_int64(s, 0) : Int64(-1))
        }
        n("nativeExecuteForString(JJ)Ljava/lang/String;") { vm, a in
            let d = try db(vm, a, 0), s = try st(vm, a, 2)
            try oneRow(vm, d, s)
            if sqlite3_column_count(s) >= 1, let p = sqlite3_column_text(s, 0) { vm.ret(text(p, sqlite3_column_bytes(s, 0))) }
            else { vm.ret(nil as VMObject?) }
        }
        n("nativeExecuteForBlobFileDescriptor(JJ)I") { vm, _ in
            throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "blob file descriptors are not supported")
        }
        // (conn, stmt, window, startPos, requiredPos, countAllRows) → (startPos << 32) | totalRows
        n("nativeExecuteForCursorWindow(JJJIIZ)J") { vm, a in
            let d = try db(vm, a, 0), s = try st(vm, a, 2)
            guard let win = RealSQL.windows[vm.aJ(a, 4)] else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "window is closed") }
            var startPos = Int(vm.aI(a, 6))
            let requiredPos = Int(vm.aI(a, 7)), countAll = vm.aI(a, 8) != 0
            let cols = Int(sqlite3_column_count(s))
            win.clear(); win.numColumns = cols
            func copyRow() -> Bool {
                var row = [SWindow.V](repeating: .null, count: cols), size = 0
                for c in 0..<cols {
                    let i = Int32(c)
                    switch sqlite3_column_type(s, i) {
                    case SQLITE_INTEGER: row[c] = .long(sqlite3_column_int64(s, i))
                    case SQLITE_FLOAT: row[c] = .double(sqlite3_column_double(s, i))
                    case SQLITE_TEXT: row[c] = .string(text(sqlite3_column_text(s, i), sqlite3_column_bytes(s, i)))
                    case SQLITE_BLOB:
                        let n = Int(sqlite3_column_bytes(s, i))
                        if let p = sqlite3_column_blob(s, i) { row[c] = .blob(Array(UnsafeBufferPointer(start: p.assumingMemoryBound(to: UInt8.self), count: n))) }
                        else { row[c] = .blob([]) }
                    default: row[c] = .null
                    }
                    size += SWindow.size(row[c])
                }
                if win.used + size > win.cap { return false }
                win.used += size; win.rows.append(row)
                return true
            }
            dexvm_sqlite_set_time(vm.currentMillis())
            var total = 0, added = 0, full = false
            while !full || countAll {
                let rc = sqlite3_step(s)
                if rc == SQLITE_ROW {
                    total += 1
                    if startPos >= total || full { continue }
                    var ok = copyRow()
                    if !ok && added > 0 && startPos + added <= requiredPos {
                        // 欲しい行が入らない: 窓を空にして、そこから入れ直す
                        win.clear(); win.numColumns = cols
                        startPos += added; added = 0
                        ok = copyRow()
                    }
                    if ok { added += 1 } else { full = true }
                } else if rc == SQLITE_DONE {
                    break
                } else {
                    sqlite3_reset(s)
                    throw try sqlThrow(vm, d, rc)
                }
            }
            sqlite3_reset(s)
            if startPos > total { startPos = total }
            vm.ret((Int64(startPos) << 32) | Int64(UInt32(truncatingIfNeeded: total)))
        }
        n("nativeGetDbLookaside(J)I") { vm, _ in vm.ret(Int32(0)) }
        n("nativeCancel(J)V") { vm, a in if let d = RealSQL.dbs[vm.aJ(a, 0)] { sqlite3_interrupt(d) } }
        n("nativeResetCancel(JZ)V") { _, _ in }
        n("nativeChanges(J)J") { vm, a in vm.ret(Int64(sqlite3_changes(try db(vm, a, 0)))) }
        n("nativeTotalChanges(J)J") { vm, a in vm.ret(Int64(sqlite3_total_changes(try db(vm, a, 0)))) }
        n("nativeLastInsertRowId(J)I") { vm, a in vm.ret(Int32(truncatingIfNeeded: sqlite3_last_insert_rowid(try db(vm, a, 0)))) }
        natives["Landroid/database/sqlite/SQLiteGlobal;", default: [:]]["nativeReleaseMemory()I"] = { vm, _ in vm.ret(Int32(0)) }
        natives["Landroid/database/sqlite/SQLiteDebug;", default: [:]]["nativeGetPagerStats(Landroid/database/sqlite/SQLiteDebug$PagerStats;)V"] = { _, _ in }

        // ---- CursorWindow ----
        func win(_ vm: VM, _ a: Int) throws -> SWindow {
            guard let x = RealSQL.windows[vm.aJ(a, 0)] else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "CursorWindow is closed") }
            return x
        }
        func field(_ vm: VM, _ a: Int) throws -> SWindow.V {
            let x = try win(vm, a)
            let r = Int(vm.aI(a, 2)), c = Int(vm.aI(a, 3))
            guard r >= 0, r < x.rows.count, c >= 0, c < x.numColumns else {
                throw try vm.makeThrow("Ljava/lang/IllegalStateException;",
                                       "Couldn't read row \(r), col \(c) from CursorWindow.  Make sure the Cursor is initialized correctly before accessing data from it.")
            }
            return x.rows[r][c]
        }
        func parseLong(_ s: String) -> Int64 {
            var v: Int64 = 0, neg = false, started = false
            for b in s.utf8 {
                if !started && (b == 0x20 || b == 0x09) { continue }
                if !started && (b == 0x2d || b == 0x2b) { neg = b == 0x2d; started = true; continue }
                guard b >= 0x30 && b <= 0x39 else { break }
                started = true
                v = v &* 10 &+ Int64(b - 0x30)
            }
            return neg ? -v : v
        }
        func parseDouble(_ s: String) -> Double {
            var t = Substring(s)
            while let f = t.first, f == " " { t = t.dropFirst() }
            var end = t.startIndex
            for i in t.indices { let c = t[i]; if c.isNumber || c == "." || c == "-" || c == "+" || c == "e" || c == "E" { end = t.index(after: i) } else { break } }
            return Double(t[t.startIndex..<end]) ?? 0
        }
        w("nativeCreate(Ljava/lang/String;I)J") { vm, a in
            let name = (vm.aR(a, 0) as? VMString)?.string ?? "<unnamed>"
            let h = RealSQL.next; RealSQL.next += 1
            RealSQL.windows[h] = SWindow(name, Int(vm.aI(a, 1)))
            vm.ret(h)
        }
        w("nativeDispose(J)V") { vm, a in RealSQL.windows[vm.aJ(a, 0)] = nil }
        w("nativeGetName(J)Ljava/lang/String;") { vm, a in vm.ret(try win(vm, a).name) }
        w("nativeClear(J)V") { vm, a in try win(vm, a).clear() }
        w("nativeGetNumRows(J)I") { vm, a in vm.ret(Int32(try win(vm, a).rows.count)) }
        w("nativeSetNumColumns(JI)Z") { vm, a in
            let x = try win(vm, a), c = Int(vm.aI(a, 2))
            if !x.rows.isEmpty && x.numColumns != c { vm.ret(false); return }
            x.numColumns = c; vm.ret(true)
        }
        w("nativeAllocRow(J)Z") { vm, a in
            let x = try win(vm, a)
            let need = 8 * x.numColumns
            if x.used + need > x.cap { vm.ret(false); return }
            x.used += need
            x.rows.append([SWindow.V](repeating: .null, count: x.numColumns))
            vm.ret(true)
        }
        w("nativeFreeLastRow(J)V") { vm, a in
            let x = try win(vm, a)
            if let r = x.rows.popLast() { for v in r { x.used -= SWindow.size(v) } }
        }
        // FIELD_TYPE_NULL = 0, INTEGER = 1, FLOAT = 2, STRING = 3, BLOB = 4
        w("nativeGetType(JII)I") { vm, a in
            switch try field(vm, a) {
            case .null: vm.ret(Int32(0))
            case .long: vm.ret(Int32(1))
            case .double: vm.ret(Int32(2))
            case .string: vm.ret(Int32(3))
            case .blob: vm.ret(Int32(4))
            }
        }
        w("nativeGetBlob(JII)[B") { vm, a in
            var bytes: [UInt8]
            switch try field(vm, a) {
            case .null: vm.ret(nil as VMObject?); return
            case .blob(let b): bytes = b
            case .string(let s): bytes = Array(s.utf8)
            case .long: throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "INTEGER data in nativeGetBlob ")
            case .double: throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "FLOAT data in nativeGetBlob ")
            }
            let arr = try vm.newArray("[B", bytes.count)
            for k in 0..<bytes.count { arr.p[k] = Int64(Int8(bitPattern: bytes[k])) }
            vm.ret(arr)
        }
        func asString(_ v: SWindow.V) -> String? {
            switch v {
            case .null: return nil
            case .string(let s): return s
            case .long(let l): return "\(l)"
            case .double(let d): return "\(d)"
            case .blob: return nil
            }
        }
        w("nativeGetString(JII)Ljava/lang/String;") { vm, a in
            let v = try field(vm, a)
            if case .blob = v { throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "Unable to convert BLOB to string") }
            if let s = asString(v) { vm.ret(s) } else { vm.ret(nil as VMObject?) }
        }
        w("nativeCopyStringToBuffer(JIILandroid/database/CharArrayBuffer;)V") { vm, a in
            let v = try field(vm, a)
            if case .blob = v { throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "Unable to convert BLOB to string") }
            let u = Array((asString(v) ?? "").utf16)
            guard let buf = vm.aR(a, 3), let fd = buf.cls.findField("data"), let fs = buf.cls.findField("sizeCopied") else { return }
            var arr = buf.fr[fd.slot] as? VMArray
            if arr == nil || arr!.count < u.count { arr = try vm.newArray("[C", u.count); buf.fr[fd.slot] = arr }
            for k in 0..<u.count { arr!.p[k] = Int64(u[k]) }
            buf.fp[fs.slot] = Int64(u.count)
        }
        w("nativeGetLong(JII)J") { vm, a in
            switch try field(vm, a) {
            case .null: vm.ret(Int64(0))
            case .long(let l): vm.ret(l)
            case .double(let d): vm.ret(d.isFinite ? Int64(max(min(d, 9.2e18), -9.2e18)) : Int64(0))
            case .string(let s): vm.ret(parseLong(s))
            case .blob: throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "Unable to convert BLOB to long")
            }
        }
        w("nativeGetDouble(JII)D") { vm, a in
            switch try field(vm, a) {
            case .null: vm.ret(Double(0))
            case .long(let l): vm.ret(Double(l))
            case .double(let d): vm.ret(d)
            case .string(let s): vm.ret(parseDouble(s))
            case .blob: throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", "Unable to convert BLOB to double")
            }
        }
        // put: (window, value, row, col)
        w("nativePutBlob(J[BII)Z") { vm, a in
            let x = try win(vm, a)
            let b = (vm.aR(a, 2) as? VMArray)?.p.map { UInt8(truncatingIfNeeded: $0) } ?? []
            vm.ret(x.put(.blob(b), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))))
        }
        w("nativePutString(JLjava/lang/String;II)Z") { vm, a in
            let x = try win(vm, a)
            vm.ret(x.put(.string(try vm.nnS(vm.aR(a, 2)).string), Int(vm.aI(a, 3)), Int(vm.aI(a, 4))))
        }
        w("nativePutLong(JJII)Z") { vm, a in
            let x = try win(vm, a)
            vm.ret(x.put(.long(vm.aJ(a, 2)), Int(vm.aI(a, 4)), Int(vm.aI(a, 5))))
        }
        w("nativePutDouble(JDII)Z") { vm, a in
            let x = try win(vm, a)
            vm.ret(x.put(.double(vm.aD(a, 2)), Int(vm.aI(a, 4)), Int(vm.aI(a, 5))))
        }
        w("nativePutNull(JII)Z") { vm, a in
            let x = try win(vm, a)
            vm.ret(x.put(.null, Int(vm.aI(a, 2)), Int(vm.aI(a, 3))))
        }
    }
}
