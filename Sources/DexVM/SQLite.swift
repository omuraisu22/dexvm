// SQLite.swift — 本物の SQLite（C の CSQLite）を Java の dexvm.Sql につなぐ。
// android.database.sqlite（framework の Java）がこれを使う。ファイルはメモリだけ（memvfs.c）
// 注意: このファイルで import Foundation をしないこと（wasm が大きくなりすぎる）
import CSQLite

extension Builtins {
    static func installSQLite(_ vm: VM) {
        let C = "Ldexvm/Sql;"
        var dbs: [Int64: OpaquePointer] = [:]
        var stmts: [Int64: OpaquePointer] = [:]
        var next: Int64 = 1
        func db(_ vm: VM, _ a: Int, _ i: Int) throws -> OpaquePointer {
            guard let d = dbs[vm.aJ(a, i)] else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "database is closed") }
            return d
        }
        func st(_ vm: VM, _ a: Int, _ i: Int) throws -> OpaquePointer {
            guard let s = stmts[vm.aJ(a, i)] else { throw try vm.makeThrow("Ljava/lang/IllegalStateException;", "statement is closed") }
            return s
        }
        func text(_ p: UnsafePointer<UInt8>?, _ n: Int32) -> String {
            guard let p = p else { return "" }
            return String(decoding: UnsafeBufferPointer(start: p, count: Int(n)), as: UTF8.self)
        }
        var n = vm.natives[C, default: [:]]
        n["open(Ljava/lang/String;I)J"] = { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let path = try vm.nnS(vm.aR(a, 0)).string
            var p: OpaquePointer?
            let flags = vm.aI(a, 1)
            let rc = sqlite3_open_v2(path, &p, flags, nil)
            guard rc == SQLITE_OK, let d = p else {
                let msg = p.map { String(cString: sqlite3_errmsg($0)) } ?? "out of memory"
                if let d = p { sqlite3_close(d) }
                throw try vm.makeThrow("Landroid/database/sqlite/SQLiteCantOpenDatabaseException;", "\(msg) (code \(rc)): \(path)")
            }
            let h = next; next += 1; dbs[h] = d
            vm.ret(h)
        }
        n["close(J)V"] = { vm, a in
            let h = vm.aJ(a, 0)
            if let d = dbs.removeValue(forKey: h) { sqlite3_close_v2(d) }
        }
        n["prepare(JLjava/lang/String;)J"] = { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let d = try db(vm, a, 0)
            let sql = try vm.nnS(vm.aR(a, 2)).string
            var s: OpaquePointer?
            let rc = sqlite3_prepare_v2(d, sql, -1, &s, nil)
            guard rc == SQLITE_OK else {
                throw try vm.makeThrow("Landroid/database/sqlite/SQLiteException;", String(cString: sqlite3_errmsg(d)) + " (code \(rc)): , while compiling: " + sql)
            }
            guard let s = s else { vm.ret(Int64(0)); return }   // 空の文
            let h = next; next += 1; stmts[h] = s
            vm.ret(h)
        }
        n["finalize(J)V"] = { vm, a in if let s = stmts.removeValue(forKey: vm.aJ(a, 0)) { sqlite3_finalize(s) } }
        n["reset(J)V"] = { vm, a in let s = try st(vm, a, 0); sqlite3_reset(s); sqlite3_clear_bindings(s) }
        n["paramCount(J)I"] = { vm, a in vm.ret(sqlite3_bind_parameter_count(try st(vm, a, 0))) }
        n["bindNull(JI)V"] = { vm, a in sqlite3_bind_null(try st(vm, a, 0), vm.aI(a, 2)) }
        n["bindLong(JIJ)V"] = { vm, a in sqlite3_bind_int64(try st(vm, a, 0), vm.aI(a, 2), vm.aJ(a, 3)) }
        n["bindDouble(JID)V"] = { vm, a in
            sqlite3_bind_double(try st(vm, a, 0), vm.aI(a, 2), Double(bitPattern: UInt64(bitPattern: vm.aJ(a, 3))))
        }
        n["bindText(JILjava/lang/String;)V"] = { vm, a in
            let s = try st(vm, a, 0), t = try vm.nnS(vm.aR(a, 3)).string
            let bytes = Array(t.utf8)
            // SQLITE_TRANSIENT（-1）: SQLite が写しを取る
            bytes.withUnsafeBufferPointer { b in
                _ = sqlite3_bind_text(s, vm.aI(a, 2), UnsafeRawPointer(b.baseAddress ?? UnsafePointer(bitPattern: 1)!).assumingMemoryBound(to: CChar.self),
                                      Int32(b.count), unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            }
        }
        n["bindBlob(JI[B)V"] = { vm, a in
            let s = try st(vm, a, 0)
            guard let arr = vm.aR(a, 3) as? VMArray else { sqlite3_bind_null(s, vm.aI(a, 2)); return }
            let bytes = arr.p.map { UInt8(truncatingIfNeeded: $0) }
            bytes.withUnsafeBufferPointer { b in
                _ = sqlite3_bind_blob(s, vm.aI(a, 2), b.baseAddress.map { UnsafeRawPointer($0) } ?? UnsafeRawPointer(bitPattern: 1)!,
                                      Int32(b.count), unsafeBitCast(-1, to: sqlite3_destructor_type.self))
            }
        }
        // 戻り値: 100 = 行がある、101 = 終わり。ほかはエラー（例外）
        n["step(JJ)I"] = { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let d = try db(vm, a, 0), s = try st(vm, a, 2)
            let rc = sqlite3_step(s)
            if rc == SQLITE_ROW || rc == SQLITE_DONE { vm.ret(rc); return }
            let msg = String(cString: sqlite3_errmsg(d))
            let ext = sqlite3_extended_errcode(d)
            sqlite3_reset(s)
            let cls: String
            switch rc & 0xff {
            case SQLITE_CONSTRAINT: cls = "SQLiteConstraintException"
            case SQLITE_FULL: cls = "SQLiteFullException"
            case SQLITE_CORRUPT, SQLITE_NOTADB: cls = "SQLiteDatabaseCorruptException"
            case SQLITE_BUSY: cls = "SQLiteDatabaseLockedException"
            case SQLITE_IOERR: cls = "SQLiteDiskIOException"
            case SQLITE_MISUSE: cls = "SQLiteMisuseException"
            default: cls = "SQLiteException"
            }
            throw try vm.makeThrow("Landroid/database/sqlite/\(cls);", "\(msg) (code \(ext))")
        }
        n["columnCount(J)I"] = { vm, a in vm.ret(sqlite3_column_count(try st(vm, a, 0))) }
        n["columnName(JI)Ljava/lang/String;"] = { vm, a in
            let s = try st(vm, a, 0)
            vm.ret(sqlite3_column_name(s, vm.aI(a, 2)).map { String(cString: $0) } ?? "")
        }
        // 1 = INTEGER, 2 = FLOAT, 3 = TEXT, 4 = BLOB, 5 = NULL（Android の Cursor は 0 = null, 1 = int, 2 = float, 3 = string, 4 = blob）
        n["columnType(JI)I"] = { vm, a in vm.ret(sqlite3_column_type(try st(vm, a, 0), vm.aI(a, 2))) }
        n["columnLong(JI)J"] = { vm, a in vm.ret(sqlite3_column_int64(try st(vm, a, 0), vm.aI(a, 2))) }
        n["columnDouble(JI)D"] = { vm, a in vm.ret(sqlite3_column_double(try st(vm, a, 0), vm.aI(a, 2))) }
        n["columnText(JI)Ljava/lang/String;"] = { vm, a in
            let s = try st(vm, a, 0), i = vm.aI(a, 2)
            let p = sqlite3_column_text(s, i)
            if p == nil { vm.ret(nil as VMObject?); return }
            vm.ret(text(p, sqlite3_column_bytes(s, i)))
        }
        n["columnBlob(JI)[B"] = { vm, a in
            let s = try st(vm, a, 0), i = vm.aI(a, 2)
            let p = sqlite3_column_blob(s, i), len = Int(sqlite3_column_bytes(s, i))
            if p == nil && sqlite3_column_type(s, i) == SQLITE_NULL { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[B", len)
            if let p = p {
                let b = p.assumingMemoryBound(to: Int8.self)
                for k in 0..<len { arr.p[k] = Int64(b[k]) }
            }
            vm.ret(arr)
        }
        n["readOnly(J)Z"] = { vm, a in vm.ret(sqlite3_stmt_readonly(try st(vm, a, 0)) != 0) }
        n["changes(J)I"] = { vm, a in vm.ret(sqlite3_changes(try db(vm, a, 0))) }
        n["lastInsertRowid(J)J"] = { vm, a in vm.ret(sqlite3_last_insert_rowid(try db(vm, a, 0))) }
        n["inTransaction(J)Z"] = { vm, a in vm.ret(sqlite3_get_autocommit(try db(vm, a, 0)) == 0) }
        n["version()Ljava/lang/String;"] = { vm, _ in vm.ret(String(cString: sqlite3_libversion())) }
        vm.natives[C] = n

        // androidx.sqlite の「アプリに入れた SQLite」（BundledSQLiteDriver。本物は libsqliteJni.so）も同じ SQLite につなぐ
        func sqlErr(_ vm: VM, _ d: OpaquePointer?, _ rc: Int32) throws -> JavaThrow {
            let msg = d.map { String(cString: sqlite3_errmsg($0)) } ?? "error"
            return try vm.makeThrow("Landroid/database/SQLException;", "Error code: \(rc), message: \(msg)")
        }
        let D = "Landroidx/sqlite/driver/bundled/BundledSQLiteDriverKt;"
        let CN = "Landroidx/sqlite/driver/bundled/BundledSQLiteConnectionKt;"
        let ST = "Landroidx/sqlite/driver/bundled/BundledSQLiteStatementKt;"
        vm.natives[D, default: [:]]["nativeThreadSafeMode()I"] = { vm, _ in vm.ret(Int32(2)) }
        vm.natives[D, default: [:]]["nativeOpen(Ljava/lang/String;I)J"] = { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let path = try vm.nnS(vm.aR(a, 0)).string
            var p: OpaquePointer?
            let rc = sqlite3_open_v2(path, &p, vm.aI(a, 1), nil)
            guard rc == SQLITE_OK, let d = p else { let e = try sqlErr(vm, p, rc); if let d = p { sqlite3_close(d) }; throw e }
            sqlite3_extended_result_codes(d, 1)
            let h = next; next += 1; dbs[h] = d
            vm.ret(h)
        }
        var cn = vm.natives[CN, default: [:]]
        cn["nativeClose(J)V"] = { vm, a in if let d = dbs.removeValue(forKey: vm.aJ(a, 0)) { sqlite3_close_v2(d) } }
        cn["nativeInTransaction(J)Z"] = { vm, a in vm.ret(sqlite3_get_autocommit(try db(vm, a, 0)) == 0) }
        cn["nativeLoadExtension(JLjava/lang/String;Ljava/lang/String;)V"] = { vm, _ in
            throw try vm.makeThrow("Landroid/database/SQLException;", "Error code: 1, message: extensions are not supported")
        }
        cn["nativePrepare(JLjava/lang/String;)J"] = { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let d = try db(vm, a, 0)
            var s: OpaquePointer?
            let rc = sqlite3_prepare_v2(d, try vm.nnS(vm.aR(a, 2)).string, -1, &s, nil)
            guard rc == SQLITE_OK else { throw try sqlErr(vm, d, rc) }
            guard let s = s else { throw try vm.makeThrow("Landroid/database/SQLException;", "Error code: 21, message: empty statement") }
            let h = next; next += 1; stmts[h] = s
            vm.ret(h)
        }
        vm.natives[CN] = cn
        var sn = vm.natives[ST, default: [:]]
        sn["nativeBindBlob(JI[B)V"] = n["bindBlob(JI[B)V"]
        sn["nativeBindDouble(JID)V"] = n["bindDouble(JID)V"]
        sn["nativeBindLong(JIJ)V"] = n["bindLong(JIJ)V"]
        sn["nativeBindNull(JI)V"] = n["bindNull(JI)V"]
        sn["nativeBindText(JILjava/lang/String;)V"] = n["bindText(JILjava/lang/String;)V"]
        sn["nativeClearBindings(J)V"] = { vm, a in sqlite3_clear_bindings(try st(vm, a, 0)) }
        sn["nativeReset(J)V"] = { vm, a in sqlite3_reset(try st(vm, a, 0)) }
        sn["nativeClose(J)V"] = n["finalize(J)V"]
        sn["nativeGetBlob(JI)[B"] = { vm, a in
            let s = try st(vm, a, 0), i = vm.aI(a, 2)
            let p = sqlite3_column_blob(s, i), len = Int(sqlite3_column_bytes(s, i))
            let arr = try vm.newArray("[B", len)
            if let p = p { let b = p.assumingMemoryBound(to: Int8.self); for k in 0..<len { arr.p[k] = Int64(b[k]) } }
            vm.ret(arr)
        }
        sn["nativeGetColumnCount(J)I"] = n["columnCount(J)I"]
        sn["nativeGetColumnName(JI)Ljava/lang/String;"] = n["columnName(JI)Ljava/lang/String;"]
        sn["nativeGetColumnType(JI)I"] = n["columnType(JI)I"]
        sn["nativeGetDouble(JI)D"] = n["columnDouble(JI)D"]
        sn["nativeGetLong(JI)J"] = n["columnLong(JI)J"]
        sn["nativeGetText(JI)Ljava/lang/String;"] = { vm, a in
            let s = try st(vm, a, 0), i = vm.aI(a, 2)
            vm.ret(text(sqlite3_column_text(s, i), sqlite3_column_bytes(s, i)))
        }
        sn["nativeStep(J)Z"] = { vm, a in
            dexvm_sqlite_set_time(vm.currentMillis())
            let s = try st(vm, a, 0)
            let rc = sqlite3_step(s)
            if rc == SQLITE_ROW { vm.ret(true); return }
            if rc == SQLITE_DONE { vm.ret(false); return }
            throw try sqlErr(vm, sqlite3_db_handle(s), rc)
        }
        vm.natives[ST] = sn
    }
}

/// SQLite（memvfs.c）のファイルのうち、アプリのデータの場所にある物を iPad の側にも置く。
/// 開く時に iPad の側から読み、コミットのたびに変わった所だけ書く（中身は SQLite のメモリにだけ持つ）
enum SQLiteHost {
    nonisolated(unsafe) static weak var vm: VM?
    static func install(_ vm: VM) {
        self.vm = vm
        dexvm_sqlite_set_hook { op, name, buf, a, b, out, outLen in
            guard let vm = SQLiteHost.vm, let name else { return 0 }
            let p = VFS.norm(String(cString: name))
            let ft = vm.vfs.files
            guard ft.hostLoc(p) != nil else { return 0 }
            switch op {
            case 1:
                guard ft.has(p), let d = ft.readAll(p) else { return 1 }
                guard let m = dexvm_sqlite_malloc(sqlite3_int64(d.count)) else { return 1 }
                d.withUnsafeBufferPointer { if let s = $0.baseAddress { m.update(from: s, count: d.count) } }
                out?.pointee = m; outLen?.pointee = sqlite3_int64(d.count)
                ft.direct(p)
                return 2
            case 2:
                ft.direct(p)
                if let buf { ft.pwrite(p, Int(a), Array(UnsafeBufferPointer(start: buf, count: Int(b)))) }
            case 3:
                ft.direct(p); ft.setSize(p, Int(a))
                if vm.vfs.mtime[p] == nil { vm.vfs.mtime[p] = vm.currentMillis() }
            case 4:
                if ft.has(p) { ft.removeValue(forKey: p) }
            case 5:
                ft.flush(p); vm.vfs.mtime[p] = vm.currentMillis()
            case 6:
                guard ft.has(p) else { return 0 }
                return a != 0 && (ft.size(p) ?? 0) == 0 ? 0 : 1
            default: break
            }
            return 0
        }
    }
}
