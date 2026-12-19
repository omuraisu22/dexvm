// 本物の Android の framework.jar を動かすための土台: android.os.Parcel の native（libbinder の Parcel と同じ並べ方）
//
// - 数は 4 バイトそろえ（int64・double は 8 バイト）、リトルエンディアン
// - String16: 長さ(int32) + UTF-16 の文字 + 0、4 バイトそろえ。null は長さ -1
// - String8: 長さ(int32) + UTF-8 + 0、4 バイトそろえ
// - Binder・FileDescriptor: プロセスが 1 つなので、オブジェクトそのものを「位置 → オブジェクト」で覚える（本物は flat_binder_object）

final class ParcelData {
    var data: [UInt8] = []
    var size = 0
    var pos = 0
    var objects: [Int: VMObject] = [:]   // データの位置 → Binder / FileDescriptor
    var allowFds = true

    @inline(__always) static func pad4(_ n: Int) -> Int { (n + 3) & ~3 }

    func ensure(_ end: Int) {
        if end > data.count { data.append(contentsOf: [UInt8](repeating: 0, count: max(end - data.count, data.count / 2 + 64))) }
    }
    /// pos から n バイト（4 そろえ）の書き込み場所を作り、その先頭を返す
    func writeInplace(_ n: Int) -> Int {
        let padded = ParcelData.pad4(n)
        let at = pos
        ensure(at + padded)
        // そろえの詰め物は 0
        for i in (at + n)..<(at + padded) { data[i] = 0 }
        pos += padded
        if pos > size { size = pos }
        return at
    }
    /// pos から n バイト（4 そろえ）読む場所。足りなければ nil
    func readInplace(_ n: Int) -> Int? {
        let padded = ParcelData.pad4(n)
        if n < 0 || pos + padded > size || padded < n { return nil }
        let at = pos
        pos += padded
        return at
    }
    func writeU32(_ v: UInt32) {
        let at = writeInplace(4)
        data[at] = UInt8(v & 0xff); data[at + 1] = UInt8((v >> 8) & 0xff); data[at + 2] = UInt8((v >> 16) & 0xff); data[at + 3] = UInt8(v >> 24)
    }
    func writeU64(_ v: UInt64) {
        let at = writeInplace(8)
        for i in 0..<8 { data[at + i] = UInt8((v >> (8 * UInt64(i))) & 0xff) }
    }
    func readU32() -> UInt32 {
        guard let at = readInplace(4) else { return 0 }
        return UInt32(data[at]) | UInt32(data[at + 1]) << 8 | UInt32(data[at + 2]) << 16 | UInt32(data[at + 3]) << 24
    }
    func readU64() -> UInt64 {
        guard let at = readInplace(8) else { return 0 }
        var v: UInt64 = 0
        for i in 0..<8 { v |= UInt64(data[at + i]) << (8 * UInt64(i)) }
        return v
    }
    func writeI32(_ v: Int32) { writeU32(UInt32(bitPattern: v)) }
    func readI32() -> Int32 { Int32(bitPattern: readU32()) }

    func writeString16(_ s: [UInt16]?) {
        guard let s = s else { writeI32(-1); return }
        writeI32(Int32(s.count))
        let at = writeInplace((s.count + 1) * 2)
        for (i, c) in s.enumerated() { data[at + 2 * i] = UInt8(c & 0xff); data[at + 2 * i + 1] = UInt8(c >> 8) }
        data[at + 2 * s.count] = 0; data[at + 2 * s.count + 1] = 0
    }
    func readString16() -> [UInt16]? {
        let n = Int(readI32())
        if n < 0 { return nil }
        guard let at = readInplace((n + 1) * 2) else { return nil }
        var out = [UInt16](repeating: 0, count: n)
        for i in 0..<n { out[i] = UInt16(data[at + 2 * i]) | UInt16(data[at + 2 * i + 1]) << 8 }
        return out
    }
    func writeString8(_ s: [UInt8]?) {
        guard let s = s else { writeI32(-1); return }
        writeI32(Int32(s.count))
        let at = writeInplace(s.count + 1)
        for (i, c) in s.enumerated() { data[at + i] = c }
        data[at + s.count] = 0
    }
    func readString8() -> [UInt8]? {
        let n = Int(readI32())
        if n < 0 { return nil }
        guard let at = readInplace(n + 1) else { return nil }
        return Array(data[at..<(at + n)])
    }
    func writeObject(_ o: VMObject?, kind: UInt32) {
        // 本物の flat_binder_object は 24 バイト（型・flags・handle/ptr・cookie）。同じ大きさを取る
        let at = pos
        writeU32(o == nil ? 0 : kind); writeU32(0); writeU64(0); writeU64(0)
        if let o = o { objects[at] = o }
    }
    func readObject() -> VMObject? {
        let at = pos
        _ = readU32(); _ = readU32(); _ = readU64(); _ = readU64()
        return objects[at]
    }
    func objects(in start: Int, _ len: Int) -> [(Int, VMObject)] {
        objects.filter { $0.key >= start && $0.key < start + len }.map { ($0.key, $0.value) }
    }
    func setSize(_ n: Int) {
        ensure(n)
        if n < size { for k in objects.keys where k >= n { objects[k] = nil } }
        size = n
        if pos > size { pos = size }
    }
}

extension VM {
    static let BINDER_TYPE_BINDER: UInt32 = 0x73622a85   // B_PACK_CHARS('s','b','*',0x85)
    static let BINDER_TYPE_FD: UInt32 = 0x66642a85
    static let PARCEL_HEADER: UInt32 = 0x53595354         // 'S','Y','S','T'

    func installRealParcel() {
        var parcels: [Int64: ParcelData] = [:]
        var next: Int64 = 1
        var allocCount: Int64 = 0
        let C = "Landroid/os/Parcel;"
        func n(_ key: String, _ f: @escaping NativeFn) { natives[C, default: [:]][key] = f }
        func P(_ vm: VM, _ a: Int) -> ParcelData {
            if let p = parcels[vm.aJ(a, 0)] { return p }
            let p = ParcelData(); parcels[vm.aJ(a, 0)] = p; return p
        }
        func bytes(_ o: VMObject?) -> VMArray? { o as? VMArray }

        n("nativeCreate()J") { vm, _ in let id = next; next += 1; parcels[id] = ParcelData(); allocCount += 1; vm.ret(id) }
        n("nativeDestroy(J)V") { vm, a in if parcels.removeValue(forKey: vm.aJ(a, 0)) != nil { allocCount -= 1 } }
        n("nativeFreeBuffer(J)V") { vm, a in let p = P(vm, a); p.data = []; p.size = 0; p.pos = 0; p.objects = [:] }
        n("getGlobalAllocCount()J") { vm, _ in vm.ret(allocCount) }
        n("getGlobalAllocSize()J") { vm, _ in vm.ret(Int64(parcels.values.reduce(0) { $0 + $1.data.count })) }
        n("nativeDataSize(J)I") { vm, a in vm.ret(Int32(P(vm, a).size)) }
        n("nativeDataAvail(J)I") { vm, a in let p = P(vm, a); vm.ret(Int32(max(0, p.size - p.pos))) }
        n("nativeDataPosition(J)I") { vm, a in vm.ret(Int32(P(vm, a).pos)) }
        n("nativeDataCapacity(J)I") { vm, a in vm.ret(Int32(P(vm, a).data.count)) }
        n("nativeSetDataSize(JI)V") { vm, a in P(vm, a).setSize(Int(vm.aI(a, 2))) }
        n("nativeSetDataPosition(JI)V") { vm, a in P(vm, a).pos = Int(vm.aI(a, 2)) }
        n("nativeSetDataCapacity(JI)V") { vm, a in let p = P(vm, a); let c = Int(vm.aI(a, 2)); if c > p.data.count { p.ensure(c) } }
        n("nativePushAllowFds(JZ)Z") { vm, a in let p = P(vm, a); let old = p.allowFds; p.allowFds = p.allowFds && vm.aI(a, 2) != 0; vm.ret(old) }
        n("nativeRestoreAllowFds(JZ)V") { vm, a in P(vm, a).allowFds = vm.aI(a, 2) != 0 }
        n("nativeMarkSensitive(J)V") { _, _ in }
        n("nativeMarkForBinder(JLandroid/os/IBinder;)V") { _, _ in }
        n("nativeIsForRpc(J)Z") { vm, _ in vm.ret(false) }
        n("nativeGetOpenAshmemSize(J)J") { vm, _ in vm.ret(Int64(0)) }
        n("nativeReadCallingWorkSourceUid(J)I") { vm, _ in vm.ret(Int32(-1)) }
        n("nativeReplaceCallingWorkSourceUid(JI)Z") { vm, _ in vm.ret(false) }

        n("nativeWriteInt(JI)I") { vm, a in P(vm, a).writeI32(vm.aI(a, 2)); vm.ret(Int32(0)) }
        n("nativeWriteLong(JJ)I") { vm, a in P(vm, a).writeU64(UInt64(bitPattern: vm.aJ(a, 2))); vm.ret(Int32(0)) }
        n("nativeWriteFloat(JF)I") { vm, a in P(vm, a).writeU32(vm.aF(a, 2).bitPattern); vm.ret(Int32(0)) }
        n("nativeWriteDouble(JD)I") { vm, a in P(vm, a).writeU64(vm.aD(a, 2).bitPattern); vm.ret(Int32(0)) }
        n("nativeReadInt(J)I") { vm, a in vm.ret(P(vm, a).readI32()) }
        n("nativeReadLong(J)J") { vm, a in vm.ret(Int64(bitPattern: P(vm, a).readU64())) }
        n("nativeReadFloat(J)F") { vm, a in vm.ret(Float(bitPattern: P(vm, a).readU32())) }
        n("nativeReadDouble(J)D") { vm, a in vm.ret(Double(bitPattern: P(vm, a).readU64())) }

        n("nativeWriteString16(JLjava/lang/String;)V") { vm, a in P(vm, a).writeString16((vm.aR(a, 2) as? VMString)?.chars) }
        n("nativeReadString16(J)Ljava/lang/String;") { vm, a in
            if let s = P(vm, a).readString16() { vm.ret(vm.str(s)) } else { vm.ret(nil as VMObject?) }
        }
        n("nativeWriteString8(JLjava/lang/String;)V") { vm, a in
            P(vm, a).writeString8((vm.aR(a, 2) as? VMString).map { Array(String(decoding: $0.chars, as: UTF16.self).utf8) })
        }
        n("nativeReadString8(J)Ljava/lang/String;") { vm, a in
            if let s = P(vm, a).readString8() { vm.ret(String(decoding: s, as: UTF8.self)) } else { vm.ret(nil as VMObject?) }
        }

        func writeBytes(_ p: ParcelData, _ arr: VMArray?, _ off: Int, _ len: Int) {
            guard let arr = arr else { p.writeI32(-1); return }
            p.writeI32(Int32(len))
            let at = p.writeInplace(len)
            for i in 0..<len { p.data[at + i] = UInt8(truncatingIfNeeded: arr.p[off + i]) }
        }
        func checkRange(_ vm: VM, _ arr: VMArray?, _ off: Int, _ len: Int) throws {
            if let arr = arr, off < 0 || len < 0 || off + len > arr.count {
                throw try vm.makeThrow("Ljava/lang/ArrayIndexOutOfBoundsException;", "length=\(arr.count); regionStart=\(off); regionLength=\(len)")
            }
        }
        n("nativeWriteByteArray(J[BII)V") { vm, a in
            let arr = bytes(vm.aR(a, 2)); let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            try checkRange(vm, arr, off, len)
            writeBytes(P(vm, a), arr, off, len)
        }
        n("nativeCreateByteArray(J)[B") { vm, a in
            let p = P(vm, a); let len = Int(p.readI32())
            guard len >= 0, len <= p.size - p.pos, let at = p.readInplace(len) else { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[B", len)
            for i in 0..<len { arr.p[i] = Int64(Int8(bitPattern: p.data[at + i])) }
            vm.ret(arr)
        }
        n("nativeReadByteArray(J[BI)Z") { vm, a in
            let p = P(vm, a); guard let arr = bytes(vm.aR(a, 2)) else { vm.ret(false); return }
            let want = Int(vm.aI(a, 3)); let len = Int(p.readI32())
            guard len == want, len <= arr.count, let at = p.readInplace(len) else { vm.ret(false); return }
            for i in 0..<len { arr.p[i] = Int64(Int8(bitPattern: p.data[at + i])) }
            vm.ret(true)
        }
        // Blob: 本物は小さいもの（16KB まで）はそのまま、それより大きいものは ashmem。ここではいつもそのまま（型 0 = BLOB_INPLACE）
        n("nativeWriteBlob(J[BII)V") { vm, a in
            let p = P(vm, a); let arr = bytes(vm.aR(a, 2)); let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            try checkRange(vm, arr, off, len)
            guard let arr = arr else { p.writeI32(-1); return }
            p.writeI32(Int32(len)); p.writeI32(0)
            let at = p.writeInplace(len)
            for i in 0..<len { p.data[at + i] = UInt8(truncatingIfNeeded: arr.p[off + i]) }
        }
        n("nativeReadBlob(J)[B") { vm, a in
            let p = P(vm, a); let len = Int(p.readI32())
            if len < 0 { vm.ret(nil as VMObject?); return }
            _ = p.readI32()
            guard let at = p.readInplace(len) else { vm.ret(nil as VMObject?); return }
            let arr = try vm.newArray("[B", len)
            for i in 0..<len { arr.p[i] = Int64(Int8(bitPattern: p.data[at + i])) }
            vm.ret(arr)
        }

        n("nativeWriteStrongBinder(JLandroid/os/IBinder;)V") { vm, a in P(vm, a).writeObject(vm.aR(a, 2), kind: VM.BINDER_TYPE_BINDER) }
        n("nativeReadStrongBinder(J)Landroid/os/IBinder;") { vm, a in vm.ret(P(vm, a).readObject()) }
        n("nativeWriteFileDescriptor(JLjava/io/FileDescriptor;)V") { vm, a in
            let p = P(vm, a)
            if !p.allowFds { throw try vm.makeThrow("Ljava/lang/RuntimeException;", "Not allowed to write file descriptors here") }
            p.writeObject(vm.aR(a, 2), kind: VM.BINDER_TYPE_FD)
        }
        n("nativeReadFileDescriptor(J)Ljava/io/FileDescriptor;") { vm, a in vm.ret(P(vm, a).readObject()) }
        n("nativeHasFileDescriptors(J)Z") { vm, a in
            let p = P(vm, a); vm.ret(p.objects.contains { $0.key < p.size && $0.value.cls.name == "Ljava/io/FileDescriptor;" })
        }
        n("nativeHasFileDescriptorsInRange(JII)Z") { vm, a in
            vm.ret(P(vm, a).objects(in: Int(vm.aI(a, 2)), Int(vm.aI(a, 3))).contains { $0.1.cls.name == "Ljava/io/FileDescriptor;" })
        }
        n("nativeHasBinders(J)Z") { vm, a in
            let p = P(vm, a); vm.ret(p.objects.contains { $0.key < p.size && $0.value.cls.name != "Ljava/io/FileDescriptor;" })
        }
        n("nativeHasBindersInRange(JII)Z") { vm, a in
            vm.ret(P(vm, a).objects(in: Int(vm.aI(a, 2)), Int(vm.aI(a, 3))).contains { $0.1.cls.name != "Ljava/io/FileDescriptor;" })
        }

        n("nativeMarshall(J)[B") { vm, a in
            let p = P(vm, a)
            if p.objects.contains(where: { $0.key < p.size }) {
                throw try vm.makeThrow("Ljava/lang/RuntimeException;", "Tried to marshall a Parcel that contained Binder objects.")
            }
            let arr = try vm.newArray("[B", p.size)
            for i in 0..<p.size { arr.p[i] = Int64(Int8(bitPattern: p.data[i])) }
            vm.ret(arr)
        }
        n("nativeMarshallArray(J[BII)I") { vm, a in
            let p = P(vm, a); guard let arr = bytes(vm.aR(a, 2)) else { vm.ret(Int32(0)); return }
            let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            let n = min(len, p.size)
            for i in 0..<n where off + i < arr.count { arr.p[off + i] = Int64(Int8(bitPattern: p.data[i])) }
            vm.ret(Int32(n))
        }
        n("nativeUnmarshall(J[BII)V") { vm, a in
            let p = P(vm, a); guard let arr = bytes(vm.aR(a, 2)) else { return }
            let off = Int(vm.aI(a, 3)), len = Int(vm.aI(a, 4))
            try checkRange(vm, arr, off, len)
            p.data = (0..<len).map { UInt8(truncatingIfNeeded: arr.p[off + $0]) }
            p.size = len; p.pos = 0; p.objects = [:]
        }
        n("nativeAppendFrom(JJII)V") { vm, a in
            let p = P(vm, a); guard let src = parcels[vm.aJ(a, 2)] else { return }
            let off = Int(vm.aI(a, 4)), len = Int(vm.aI(a, 5))
            guard off >= 0, len >= 0, off + len <= src.size else {
                throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Bad offset or length")
            }
            let at = p.pos
            p.ensure(at + len)
            for i in 0..<len { p.data[at + i] = src.data[off + i] }
            for (k, o) in src.objects(in: off, len) { p.objects[at + k - off] = o }
            p.pos += len
            if p.pos > p.size { p.size = p.pos }
        }
        n("nativeCompareData(JJ)I") { vm, a in
            let x = P(vm, a); guard let y = parcels[vm.aJ(a, 2)] else { vm.ret(Int32(-1)); return }
            if x.size != y.size { vm.ret(Int32(x.size < y.size ? -1 : 1)); return }
            for i in 0..<x.size where x.data[i] != y.data[i] { vm.ret(Int32(Int(x.data[i]) - Int(y.data[i]))); return }
            vm.ret(Int32(0))
        }
        n("nativeCompareDataInRange(JIJII)Z") { vm, a in
            let x = P(vm, a); guard let y = parcels[vm.aJ(a, 3)] else { vm.ret(false); return }
            let xo = Int(vm.aI(a, 2)), yo = Int(vm.aI(a, 5)), len = Int(vm.aI(a, 6))
            guard xo >= 0, yo >= 0, len >= 0, xo + len <= x.size, yo + len <= y.size else {
                throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", "Bad offset or length")
            }
            for i in 0..<len where x.data[xo + i] != y.data[yo + i] { vm.ret(false); return }
            vm.ret(true)
        }

        // インターフェースの印: strict mode の決まり・work source・'SYST'・名前（本物の writeInterfaceToken と同じ並び）
        n("nativeWriteInterfaceToken(JLjava/lang/String;)V") { vm, a in
            let p = P(vm, a)
            p.writeI32(Int32(bitPattern: 0x40000000))   // STRICT_MODE_PENALTY_GATHER
            p.writeI32(-1)                            // kUnsetWorkSource
            p.writeU32(VM.PARCEL_HEADER)
            p.writeString16((vm.aR(a, 2) as? VMString)?.chars)
        }
        n("nativeEnforceInterface(JLjava/lang/String;)V") { vm, a in
            let p = P(vm, a)
            _ = p.readI32(); _ = p.readI32()
            let header = p.readU32()
            let got = p.readString16()
            let want = (vm.aR(a, 2) as? VMString)?.chars
            if header != VM.PARCEL_HEADER || got != want {
                let g = got.map { String(decoding: $0, as: UTF16.self) } ?? "null"
                throw try vm.makeThrow("Ljava/lang/SecurityException;", "Binder invocation to an incorrect interface: \(g)")
            }
        }
        n("nativeSignalExceptionForError(I)V") { vm, a in
            let e = vm.aI(a, 0)
            switch e {
            case -12: throw try vm.makeThrow("Ljava/lang/OutOfMemoryError;", nil)
            case -22: throw try vm.makeThrow("Ljava/lang/IllegalArgumentException;", nil)
            case -1: throw try vm.makeThrow("Ljava/lang/SecurityException;", "Permission denied")
            default: throw try vm.makeThrow("Ljava/lang/RuntimeException;", "Unknown binder error code. 0x\(String(UInt32(bitPattern: e), radix: 16))")
            }
        }
        n("nativeMarshallBuffer(JLjava/nio/ByteBuffer;II)I") { vm, _ in
            throw try vm.makeThrow("Ljava/lang/UnsupportedOperationException;", "Parcel.marshall(ByteBuffer)")
        }
        n("nativeUnmarshallBuffer(JLjava/nio/ByteBuffer;II)V") { vm, _ in
            throw try vm.makeThrow("Ljava/lang/UnsupportedOperationException;", "Parcel.unmarshall(ByteBuffer)")
        }
    }
}
