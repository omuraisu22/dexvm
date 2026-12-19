// NativeThreads.swift — ネイティブ部品（.so）の中のスレッド（pthread）
//
// pthread_create は、Java のスレッド（dexvm.sys.NativeThread）を 1 本作って、その中でゲストの関数を動かす。
// こうすると、Java のスレッドと同じ鍵（GIL）・同じ待ち方（blockCurrent）で動くので、
// ネイティブのスレッドが Java を呼んでも、Java のスレッドがネイティブを呼んでも、同じ仕組みで順番に動く。
// mutex・cond・rwlock・once・sleep は、ゲストのメモリには状態を書かず、番地ごとに Swift の表で持つ。

final class NThread {
    let handle: UInt64
    var done = false
    var ret: UInt64 = 0
    var detached = false
    var tid: UInt64 = 0
    var started = false
    init(_ h: UInt64) { handle = h }
}
final class NMutex {
    var owner: ObjectIdentifier?
    var count = 0
    var waiting = 0
    /// 0 ふつう・1 何度でも取れる（recursive）・2 調べる（errorcheck）
    var type: UInt32 = 0
}
final class NWaiter { var woke = false }
final class NCond {
    var waiters: [NWaiter] = []
    var monotonic = false
}
final class NRwLock {
    var readers = 0
    var writer: ObjectIdentifier?
    var waiting = 0
}
/// pthread_exit（関数の途中で抜ける）
struct NativeThreadExit: Error { let value: UInt64 }

extension NativeRuntime {
    var threadsAvailable: Bool { vm.sched != nil && vm.curThread != nil }

    /// cond が true になるまで（deadline は Java の時計の ns）。待つ間は鍵を放す。true = 条件がそろった
    func waitFor(deadline: Int64?, _ cond: @escaping () -> Bool) throws -> Bool {
        if cond() { return true }
        guard threadsAvailable else {
            // スレッドの仕組みが無い（1 本で動く版）: start されたスレッドを順に動かしてみる
            while !cond() {
                if let d = deadline, vm.javaNanos() >= d { return false }
                if !(try vm.runOneRealThread()) { return cond() }
            }
            return true
        }
        while !cond() {
            if let d = deadline, vm.javaNanos() >= d { return false }
            try vm.blockCurrent(deadline: deadline) { cond() }
        }
        return true
    }

    func mutex(_ a: UInt64) -> NMutex {
        if let m = mutexes[a] { return m }
        let m = NMutex()
        // 静的な初期値（bionic）: 0x4000 = recursive・0x8000 = errorcheck
        let w = (try? mem.r32(a)) ?? 0
        m.type = w & 0xc000 == 0x4000 ? 1 : (w & 0xc000 == 0x8000 ? 2 : 0)
        mutexes[a] = m
        return m
    }
    /// 0 = 取れた・16 = EBUSY・35 = EDEADLK
    func mutexLock(_ a: UInt64, try_: Bool = false) throws -> UInt64 {
        let m = mutex(a), me = curKey
        if m.owner == nil { m.owner = me; m.count = 1; return 0 }
        if m.owner == me {
            if m.type == 1 { m.count += 1; return 0 }
            if try_ { return 16 }
            warnOnce("pthread_mutex_lock: 同じスレッドが同じ鍵を 2 回取ろうとしました（止まらないよう EDEADLK を返します）")
            return 35
        }
        if try_ { return 16 }
        m.waiting += 1
        defer { m.waiting -= 1 }
        _ = try waitFor(deadline: nil) { m.owner == nil }
        if m.owner != nil { return 35 }   // スレッドの仕組みが無く、ほかに動かすものも無い
        m.owner = me; m.count = 1
        return 0
    }
    func mutexUnlock(_ a: UInt64) -> UInt64 {
        let m = mutex(a)
        guard m.owner == curKey else { return m.owner == nil ? 0 : 1 }   // EPERM
        m.count -= 1
        if m.count <= 0 {
            m.owner = nil; m.count = 0
            if m.waiting > 0 { vm.gilYieldAlways() }
        }
        return 0
    }

    /// cond を待つ。deadline は Java の時計。0 = 起こされた・110 = ETIMEDOUT
    func condWait(_ c: UInt64, _ m: UInt64, deadline: Int64?) throws -> UInt64 {
        let cv = conds[c] ?? { let n = NCond(); conds[c] = n; return n }()
        let mx = mutex(m)
        let saved = max(mx.count, 1)
        let w = NWaiter()
        cv.waiters.append(w)
        if mx.owner == curKey { mx.owner = nil; mx.count = 0 }
        let ok = try waitFor(deadline: deadline) { w.woke }
        cv.waiters.removeAll { $0 === w }
        // 鍵を取り直す
        mx.waiting += 1
        _ = try waitFor(deadline: nil) { mx.owner == nil }
        mx.waiting -= 1
        mx.owner = curKey; mx.count = saved
        return ok ? 0 : 110
    }
    /// timespec（絶対の時刻）→ Java の時計の期限
    func deadline(abs at: UInt64, monotonic: Bool) throws -> Int64? {
        if at == 0 { return nil }
        let sec = Int64(bitPattern: try mem.r64(at)), nsec = Int64(bitPattern: try mem.r64(at + 8))
        let target = sec &* 1_000_000_000 &+ nsec
        let now = monotonic ? vm.javaNanos() : { let t = NativeClock.ts(realtime: true); return t.0 * 1_000_000_000 + t.1 }()
        return vm.javaNanos() &+ max(0, target &- now)
    }
    func sleepNs(_ ns: Int64) throws {
        if ns <= 0 { vm.gilYieldAlways(); return }
        guard threadsAvailable else { return }
        let d = vm.javaNanos() &+ ns
        _ = try waitFor(deadline: d) { false }
    }

    /// 今のスレッドの pthread_t（無ければ作る）
    func selfThread() -> UInt64 {
        let k = curKey
        if let h = selfHandle[k] { return h }
        let h = heap.alloc(64)
        let t = NThread(h); t.started = true; t.detached = true
        t.tid = javaTid()
        nthreads[h] = t
        selfHandle[k] = h
        return h
    }

    /// NativeThread.run0 の中身（新しい Java のスレッドの中）
    func threadBody(fn: UInt64, arg: UInt64, handle: UInt64) {
        let k = curKey
        selfHandle[k] = handle
        let t = nthreads[handle]
        let tid = javaTid()
        t?.tid = tid; t?.started = true
        let c = cpu()
        try? mem.w64(c.tpidr + 8, tid)
        var ret: UInt64 = 0
        do { ret = try call(fn, [arg]).x0 }
        catch let e as NativeThreadExit { ret = e.value }
        catch let e as JavaThrow {
            // 本物（ART）: 例外を持ったままスレッドが終わると Thread.dispatchUncaughtException → 係（ふつうはアプリが終わる）
            log("ネイティブのスレッドで受け止められなかった例外: " + vm.throwableText(e.obj))
            do { try vm.dispatchUncaughtOnCurrent(e.obj) } catch { log("ネイティブのスレッドの例外を係に渡す途中: \(error)") }
        }
        catch { log("ネイティブのスレッドが止まりました: \(error)") }
        // pthread_key の後片付け（値のあるもの）
        if let vals = tlsValues[k] {
            for (key, v) in vals where v != 0 { if let d = keyDtors[key], d != 0 { _ = try? call(d, [v]) } }
        }
        tlsValues[k] = nil
        jni.perThread[k] = nil
        selfHandle[k] = nil
        if let c = cpus.removeValue(forKey: k) {
            if c.stackBase != 0 { freeStacks.append(c.stackBase) }
            if c.tls != 0 { heap.free(c.tls) }
        }
        if let t = t {
            t.ret = ret; t.done = true
            if t.detached { nthreads[handle] = nil; heap.free(handle) }
        }
    }

    func installThreads() {
        // Java の NativeThread.run0(fn, arg, handle)
        vm.natives["Ldexvm/sys/NativeThread;", default: [:]]["run0(JJJ)V"] = { [unowned self] vm, a in
            self.threadBody(fn: UInt64(bitPattern: vm.p[a]), arg: UInt64(bitPattern: vm.p[a + 2]), handle: UInt64(bitPattern: vm.p[a + 4]))
        }
        var s = shims
        defer { shims = s }

        s["pthread_attr_init"] = { rt, c in
            try rt.mem.fill(c.X(0), 0, 56)
            try rt.mem.w64(c.X(0) + 16, 1 << 20); try rt.mem.w64(c.X(0) + 24, 4096)
            c.setX(0, 0)
        }
        s["pthread_attr_setdetachstate"] = { rt, c in
            let f = try rt.mem.r32(c.X(0))
            try rt.mem.w32(c.X(0), c.X(1) == 1 ? f | 1 : f & ~1); c.setX(0, 0)
        }
        s["pthread_attr_getdetachstate"] = { rt, c in try rt.mem.w32(c.X(1), try rt.mem.r32(c.X(0)) & 1); c.setX(0, 0) }
        s["pthread_attr_setstacksize"] = { rt, c in try rt.mem.w64(c.X(0) + 16, c.X(1)); c.setX(0, 0) }
        s["pthread_attr_getstacksize"] = { rt, c in try rt.mem.w64(c.X(1), 1 << 20); c.setX(0, 0) }

        s["pthread_create"] = { rt, c in
            let out = c.X(0), attr = c.X(1), fn = c.X(2), arg = c.X(3)
            let h = rt.heap.alloc(64)
            try rt.mem.fill(h, 0, 64)
            let t = NThread(h)
            if attr != 0, try rt.mem.r32(attr) & 1 != 0 { t.detached = true }
            rt.nthreads[h] = t
            try rt.mem.w64(out, h)
            do {
                let cls = try rt.vm.findClass("Ldexvm/sys/NativeThread;")
                guard let ctor = cls.findMethod("<init>(Ljava/lang/String;JJJ)V") else { throw NativeStop(description: "NativeThread が古い") }
                let o = rt.vm.newObject(cls)
                let name = rt.vm.str("pthread-\(rt.nthreads.count)")
                try rt.vm.invoke(ctor, args: [.ref(o), .ref(name), .int(Int64(bitPattern: fn)), .int(0), .int(Int64(bitPattern: arg)), .int(0), .int(Int64(bitPattern: h)), .int(0)])
                try rt.vm.invokeVirtual(o, "start()V")
                c.setX(0, 0)
            } catch {
                rt.warnOnce("pthread_create: スレッドを作れませんでした: \(error)")
                rt.nthreads[h] = nil; rt.heap.free(h)
                c.setX(0, 11)   // EAGAIN
            }
        }
        s["pthread_join"] = { rt, c in
            let h = c.X(0)
            guard let t = rt.nthreads[h], !t.detached else { c.setX(0, 3); return }   // ESRCH（または EINVAL の代わり）
            if h == rt.selfHandle[rt.curKey] { c.setX(0, 35); return }
            let ok = try rt.waitFor(deadline: nil) { t.done }
            guard ok else { rt.warnOnce("pthread_join: スレッドが終わりません（1 本で動く版）"); c.setX(0, 35); return }
            if c.X(1) != 0 { try rt.mem.w64(c.X(1), t.ret) }
            rt.nthreads[h] = nil; rt.heap.free(h)
            c.setX(0, 0)
        }
        s["pthread_detach"] = { rt, c in
            guard let t = rt.nthreads[c.X(0)] else { c.setX(0, 3); return }
            t.detached = true
            if t.done { rt.nthreads[c.X(0)] = nil; rt.heap.free(c.X(0)) }
            c.setX(0, 0)
        }
        s["pthread_exit"] = { _, c in throw NativeThreadExit(value: c.X(0)) }
        s["pthread_self"] = { rt, c in c.setX(0, rt.selfThread()) }
        s["pthread_equal"] = { _, c in c.setX(0, c.X(0) == c.X(1) ? 1 : 0) }
        s["gettid"] = { rt, c in let h = rt.selfThread(); c.setX(0, rt.nthreads[h]?.tid ?? rt.javaTid()) }
        s["pthread_gettid_np"] = { rt, c in c.setX(0, rt.nthreads[c.X(0)]?.tid ?? rt.javaTid()) }
        s["pthread_kill"] = { rt, c in
            if let t = rt.nthreads[c.X(0)], !t.done { c.setX(0, 0) } else if rt.nthreads[c.X(0)] == nil { c.setX(0, 3) } else { c.setX(0, 0) }
        }

        // mutex
        s["pthread_mutexattr_init"] = { rt, c in try rt.mem.w32(c.X(0), 0); c.setX(0, 0) }
        s["pthread_mutexattr_settype"] = { rt, c in try rt.mem.w32(c.X(0), UInt32(truncatingIfNeeded: c.X(1)) & 3); c.setX(0, 0) }
        s["pthread_mutexattr_gettype"] = { rt, c in try rt.mem.w32(c.X(1), try rt.mem.r32(c.X(0)) & 3); c.setX(0, 0) }
        s["pthread_mutex_init"] = { rt, c in
            let m = NMutex()
            if c.X(1) != 0 { m.type = try rt.mem.r32(c.X(1)) & 3 }
            rt.mutexes[c.X(0)] = m
            try rt.mem.w32(c.X(0), m.type == 1 ? 0x4000 : (m.type == 2 ? 0x8000 : 0))
            c.setX(0, 0)
        }
        s["pthread_mutex_destroy"] = { rt, c in rt.mutexes[c.X(0)] = nil; c.setX(0, 0) }
        s["pthread_mutex_lock"] = { rt, c in c.setX(0, try rt.mutexLock(c.X(0))) }
        s["pthread_mutex_trylock"] = { rt, c in c.setX(0, try rt.mutexLock(c.X(0), try_: true)) }
        s["pthread_mutex_timedlock"] = s["pthread_mutex_lock"]
        s["pthread_mutex_unlock"] = { rt, c in c.setX(0, rt.mutexUnlock(c.X(0))) }
        s["pthread_spin_init"] = { rt, c in rt.mutexes[c.X(0)] = NMutex(); c.setX(0, 0) }
        s["pthread_spin_lock"] = s["pthread_mutex_lock"]
        s["pthread_spin_trylock"] = s["pthread_mutex_trylock"]
        s["pthread_spin_unlock"] = s["pthread_mutex_unlock"]
        s["pthread_spin_destroy"] = s["pthread_mutex_destroy"]

        // cond
        s["pthread_condattr_init"] = { rt, c in try rt.mem.w32(c.X(0), 0); c.setX(0, 0) }
        s["pthread_condattr_setclock"] = { rt, c in try rt.mem.w32(c.X(0), UInt32(truncatingIfNeeded: c.X(1))); c.setX(0, 0) }
        s["pthread_cond_init"] = { rt, c in
            let n = NCond()
            if c.X(1) != 0 { n.monotonic = try rt.mem.r32(c.X(1)) == 1 }
            rt.conds[c.X(0)] = n; c.setX(0, 0)
        }
        s["pthread_cond_destroy"] = { rt, c in rt.conds[c.X(0)] = nil; c.setX(0, 0) }
        s["pthread_cond_signal"] = { rt, c in
            if let cv = rt.conds[c.X(0)], let w = cv.waiters.first(where: { !$0.woke }) { w.woke = true }
            c.setX(0, 0)
        }
        s["pthread_cond_broadcast"] = { rt, c in
            if let cv = rt.conds[c.X(0)] { for w in cv.waiters { w.woke = true } }
            c.setX(0, 0)
        }
        s["pthread_cond_wait"] = { rt, c in c.setX(0, try rt.condWait(c.X(0), c.X(1), deadline: nil)) }
        s["pthread_cond_timedwait"] = { rt, c in
            let mono = rt.conds[c.X(0)]?.monotonic ?? false
            c.setX(0, try rt.condWait(c.X(0), c.X(1), deadline: try rt.deadline(abs: c.X(2), monotonic: mono)))
        }
        s["pthread_cond_timedwait_monotonic_np"] = { rt, c in c.setX(0, try rt.condWait(c.X(0), c.X(1), deadline: try rt.deadline(abs: c.X(2), monotonic: true))) }
        s["pthread_cond_timedwait_monotonic"] = s["pthread_cond_timedwait_monotonic_np"]
        s["pthread_cond_clockwait"] = { rt, c in c.setX(0, try rt.condWait(c.X(0), c.X(1), deadline: try rt.deadline(abs: c.X(3), monotonic: c.X(2) == 1))) }
        s["pthread_cond_timeout_np"] = { rt, c in
            c.setX(0, try rt.condWait(c.X(0), c.X(1), deadline: rt.vm.javaNanos() &+ Int64(c.X(2) & 0xffff_ffff) * 1_000_000))
        }

        // rwlock
        func rw(_ rt: NativeRuntime, _ a: UInt64) -> NRwLock {
            if let l = rt.rwlocks[a] { return l }
            let l = NRwLock(); rt.rwlocks[a] = l; return l
        }
        s["pthread_rwlock_init"] = { rt, c in rt.rwlocks[c.X(0)] = NRwLock(); c.setX(0, 0) }
        s["pthread_rwlock_destroy"] = { rt, c in rt.rwlocks[c.X(0)] = nil; c.setX(0, 0) }
        s["pthread_rwlock_rdlock"] = { rt, c in
            let l = rw(rt, c.X(0)), me = rt.curKey
            if l.writer == me { c.setX(0, 35); return }
            l.waiting += 1; defer { l.waiting -= 1 }
            _ = try rt.waitFor(deadline: nil) { l.writer == nil }
            l.readers += 1; c.setX(0, 0)
        }
        s["pthread_rwlock_tryrdlock"] = { rt, c in
            let l = rw(rt, c.X(0))
            if l.writer != nil { c.setX(0, 16) } else { l.readers += 1; c.setX(0, 0) }
        }
        s["pthread_rwlock_wrlock"] = { rt, c in
            let l = rw(rt, c.X(0)), me = rt.curKey
            if l.writer == me { c.setX(0, 35); return }
            l.waiting += 1; defer { l.waiting -= 1 }
            _ = try rt.waitFor(deadline: nil) { l.writer == nil && l.readers == 0 }
            l.writer = me; c.setX(0, 0)
        }
        s["pthread_rwlock_trywrlock"] = { rt, c in
            let l = rw(rt, c.X(0))
            if l.writer != nil || l.readers > 0 { c.setX(0, 16) } else { l.writer = rt.curKey; c.setX(0, 0) }
        }
        s["pthread_rwlock_timedrdlock"] = s["pthread_rwlock_rdlock"]
        s["pthread_rwlock_timedwrlock"] = s["pthread_rwlock_wrlock"]
        s["pthread_rwlock_unlock"] = { rt, c in
            let l = rw(rt, c.X(0))
            if l.writer == rt.curKey { l.writer = nil } else if l.readers > 0 { l.readers -= 1 }
            if l.waiting > 0 { rt.vm.gilYieldAlways() }
            c.setX(0, 0)
        }

        // once（0 = まだ・1 = 動かしている・2 = 済み）
        s["pthread_once"] = { rt, c in
            let o = c.X(0)
            let st = try rt.mem.r32(o)
            if st == 0 {
                try rt.mem.w32(o, 1)
                try rt.call(c.X(1))
                try rt.mem.w32(o, 2)
            } else if st == 1 {
                _ = try rt.waitFor(deadline: nil) { ((try? rt.mem.r32(o)) ?? 2) != 1 }
            }
            c.setX(0, 0)
        }

        // スレッドごとの値（pthread_key）
        s["pthread_key_create"] = { rt, c in
            let k = rt.nextKey; rt.nextKey += 1
            rt.keyDtors[k] = c.X(1)
            try rt.mem.w32(c.X(0), k); c.setX(0, 0)
        }
        s["pthread_key_delete"] = { rt, c in
            let k = UInt32(truncatingIfNeeded: c.X(0))
            rt.keyDtors[k] = nil
            for t in rt.tlsValues.keys { rt.tlsValues[t]?[k] = nil }
            c.setX(0, 0)
        }
        s["pthread_getspecific"] = { rt, c in c.setX(0, rt.tlsValues[rt.curKey]?[UInt32(truncatingIfNeeded: c.X(0))] ?? 0) }
        s["pthread_setspecific"] = { rt, c in rt.tlsValues[rt.curKey, default: [:]][UInt32(truncatingIfNeeded: c.X(0))] = c.X(1); c.setX(0, 0) }

        // 眠る・ゆずる
        s["sched_yield"] = { rt, c in rt.vm.gilYieldAlways(); c.setX(0, 0) }
        s["nanosleep"] = { rt, c in
            let a = c.X(0)
            let ns = Int64(bitPattern: try rt.mem.r64(a)) &* 1_000_000_000 &+ Int64(bitPattern: try rt.mem.r64(a + 8))
            try rt.sleepNs(ns)
            if c.X(1) != 0 { try rt.mem.fill(c.X(1), 0, 16) }
            c.setX(0, 0)
        }
        s["usleep"] = { rt, c in try rt.sleepNs(Int64(c.X(0) & 0xffff_ffff) &* 1000); c.setX(0, 0) }
        s["sleep"] = { rt, c in try rt.sleepNs(Int64(c.X(0) & 0xffff_ffff) &* 1_000_000_000); c.setX(0, 0) }
        s["clock_nanosleep"] = { rt, c in
            let a = c.X(2)
            let v = Int64(bitPattern: try rt.mem.r64(a)) &* 1_000_000_000 &+ Int64(bitPattern: try rt.mem.r64(a + 8))
            if c.X(1) & 1 != 0 {
                let now = c.X(0) == 0 ? { let t = NativeClock.ts(realtime: true); return t.0 * 1_000_000_000 + t.1 }() : rt.vm.javaNanos()
                try rt.sleepNs(v &- now)
            } else { try rt.sleepNs(v) }
            c.setX(0, 0)
        }
    }
}
