// RealThreads.swift — 本物モードのスレッド（本物では ART の thread.cc・monitor.cc・java_lang_Thread.cc・java_lang_Object.cc）
//
// Java のスレッド 1 本 = OS のスレッド 1 本（pthread）。ただし VM を動かせるのは一度に 1 本だけ（GIL という鍵を持っているスレッド）。
//  ・鍵を渡すのは: 待つ時（wait・park・sleep・synchronized の取り合い・Looper の待ち）、終わる時、
//    それと、ほかに待っているスレッドがいれば一定の命令ごと（同じスレッドばかり動かないように）
//  ・待っているスレッドは「起きる条件」を持つ。鍵が空いた時にだけ（＝誰も VM を触っていない時に）条件を見る
//  ・試験（dexrun, virtualTime）では、全部のスレッドが待っていて時間の決まりがあれば、その時刻まで時計を進める
//    （時間の決まりも無ければ「全部ひま」= idle。主の Looper はそれで終わる）
// OS のスレッドが無い所（今の wasm）では osThreads = false で、前の仮のやり方（RealThreadsLegacy）を使う。

#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(WASILibc)
import WASILibc
#endif
#if DEXVM_THREADS
import CThreads
#endif

/// Java のスレッド 1 本
final class JThread {
    let id: Int32
    var obj: VMObject?                 // java.lang.Thread
    var name: String
    // レジスタのスタックなど（VM のものと入れ替える）
    let stackSize: Int
    let p: UnsafeMutablePointer<Int64>
    let r: UnsafeMutablePointer<VMObject?>
    let frameBuf: UnsafeMutablePointer<Unmanaged<VMMethod>?>
    var sp = 0, depth = 0, retP: Int64 = 0
    var retR: VMObject?
    /// r（と p）の、ここまでは初めの値を入れてある（使う所だけ触るので、使わないページはメモリに乗らない）
    var rInit = 0
    let ownsStack: Bool
    /// この下までネイティブのスタックが伸びたら StackOverflowError（0 は調べない）。wasm には守りのページが無いので自分で調べる
    var stackFloor: UInt = 0
    #if STACKPROBE
    var stackTop: UInt = 0, stackLow: UInt = .max, maxSp = 0
    #endif
    // 待ち合わせ（鍵を持つスレッドだけが書く）
    var interrupted = false
    /// 待っている間の起きる条件（鍵が空いている時だけ呼ぶ）
    var wakeCond: (() -> Bool)?
    var permit = false
    var notified = false
    var status: Int32 = 1               // Thread.State の番号: 0 NEW 1 RUNNABLE 2 BLOCKED 3 WAITING 4 TIMED_WAITING 5 TERMINATED
    var alive = true
    var daemon = false
    /// Android の nice（Process.setThreadPriority）。-4（画面）以下と主のスレッドは、鍵を先に取る
    var nice: Int32 = 0
    var prio: Bool { id == 1 || nice <= -4 }
    // スケジューラ（Sched.mutex の中で読み書き）
    var blocked = false
    var deadline: Int64? = nil          // Java の時計（ナノ秒）
    var timeouts = 0                    // 期限が来て起きた回数（ログ用）
    var timeoutsLogged = 0
    // 時間の使い方（ナノ秒・ログ用）: 鍵を待った・待ち合わせ（sleep・wait・Looper）・鍵を放して外の世界を待った
    var gilWaitNs: Int64 = 0, blockedNs: Int64 = 0, outsideNs: Int64 = 0
    var gilStart: Int64 = 0, blockStart: Int64 = 0, outStart: Int64 = 0   // 今その最中なら始まった時刻（0 は最中でない）
    /// スレッドありの wasm: このスレッドを動かす Worker の番号（wasi の thread-spawn が返した番号。0 は知らない・主）
    var wasiTid: Int32 = 0
    var loggedAt: Int64 = 0, loggedGil: Int64 = 0, loggedBlocked: Int64 = 0, loggedOutside: Int64 = 0

    init(id: Int32, name: String, stackSize: Int) {
        self.id = id; self.name = name; self.stackSize = stackSize
        p = .allocate(capacity: stackSize)
        r = .allocate(capacity: stackSize)
        rInit = min(stackSize, 4096)
        p.initialize(repeating: 0, count: rInit); r.initialize(repeating: nil, count: rInit)
        frameBuf = .allocate(capacity: 2600)
        ownsStack = true
    }
    /// VM が最初から持っているスタック（主のスレッド）
    init(main vm: VM) {
        id = 1; name = "main"; stackSize = vm.stackSize
        p = vm.p; r = vm.r; frameBuf = vm.frameBuf; ownsStack = false; rInit = vm.rInit
    }
    func free() {
        guard ownsStack else { return }
        r.deinitialize(count: rInit); r.deallocate(); p.deallocate(); frameBuf.deallocate()
    }
}

/// synchronized の鍵（本物の Monitor）
final class VMMonitor {
    var owner: JThread?
    var count = 0
    var waiters: [JThread] = []
    var contenders = 0
}

/// 鍵（GIL）と待ち合わせ
final class Sched {
    #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
    var mutex = pthread_mutex_t()
    var cond = pthread_cond_t()
    #endif
    var held = true                     // 主のスレッドが最初から持っている
    var nextTicket: UInt64 = 0, serving: UInt64 = 0
    /// 先に取るスレッド（主・画面・音）の順番。prioAfter までの普通の番は先に通す（ゆずった時に 1 本だけ動かすため）
    var pNext: UInt64 = 0, pServing: UInt64 = 0, prioAfter: UInt64 = 0
    func updateHint() { waitingHint.pointee = Int(nextTicket - serving) + Int(pNext - pServing) }
    /// 鍵を待っている数（鍵を持つスレッドが、鍵を手放すかどうか決めるのに使う。だいたいの値でよい）
    let waitingHint = UnsafeMutablePointer<Int>.allocate(capacity: 1)
    var all: [JThread] = []             // 生きているスレッド
    var idle = false                    // 全部のスレッドが、時間の決まり無しで待っている
    var external = false                // 外（ページ）から知らせが来た
    /// 動けなくなったスレッドの知らせ（VM.deadCell）を、ここまで見た
    var deadSeen: Int32 = 0
    /// 片付けたスレッドのログ（鍵を取ってから出す）
    var reapLog: [String] = []

    init() {
        waitingHint.pointee = 0
        #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
        pthread_mutex_init(&mutex, nil)
        pthread_cond_init(&cond, nil)
        #endif
    }
    func lock() {
        #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
        pthread_mutex_lock(&mutex)
        #endif
    }
    func unlock() {
        #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
        pthread_mutex_unlock(&mutex)
        #endif
    }
    func broadcast() {
        #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
        pthread_cond_broadcast(&cond)
        #endif
    }
    /// 待つ（realNanos 後まで。nil ならずっと）。mutex を持って呼ぶ
    func wait(realNanos: Int64?) {
        #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
        if let n = realNanos {
            var now = timespec()
            #if DEXVM_THREADS
            dexvm_now_realtime(&now)
            #else
            clock_gettime(CLOCK_REALTIME, &now)
            #endif
            let total = Int64(now.tv_nsec) + max(0, min(n, 3_600_000_000_000))
            var ts = timespec()
            ts.tv_sec = now.tv_sec + .init(total / 1_000_000_000)
            ts.tv_nsec = .init(total % 1_000_000_000)
            pthread_cond_timedwait(&cond, &mutex, &ts)
        } else {
            pthread_cond_wait(&cond, &mutex)
        }
        #endif
    }
}

#if DEXVM_THREADS || canImport(Glibc) || canImport(Darwin)
extension VM {
    /// このスレッドをずっと止める（アプリが自分を終わらせた時。ページが Worker を閉じるまで）
    public static func waitForever() -> Never {
        var m = pthread_mutex_t(), c = pthread_cond_t()
        pthread_mutex_init(&m, nil); pthread_cond_init(&c, nil)
        pthread_mutex_lock(&m)
        while true { pthread_cond_wait(&c, &m) }
    }
}
#endif

/// 試験で、全部のスレッドが待っていた時に主の Looper を終わらせる印（VM.blockCurrent が返す）
enum WakeReason { case condition, timeout, idle }

extension VM {
    /// OS のスレッドが使えるか（本物モードの時だけ使う）
    /// 試験用: dexrun の NOTHR=1 で、Linux でも wasm と同じ「スレッド 1 本」のやり方にする
    nonisolated(unsafe) public static var disableOSThreads = false
    /// スレッドありの wasm で、ページが VM を Worker に入れて動かしている（スレッド 1 本ごとに Worker 1 つ）
    nonisolated(unsafe) public static var wasmThreads = false
    /// 主・画面・音のスレッドが鍵を先に取る（false で、前と同じ来た順）
    nonisolated(unsafe) public static var priorityTurns = true
    /// スレッドありの wasm: 今 pthread_create で頼んだスレッドの Worker の番号を聞く（ページの Worker が答える）
    nonisolated(unsafe) public static var spawnedTidHook: (() -> Int32)? = nil
    /// スレッドありの wasm: 動けなくなった（Worker を作れなかった・Worker が止まった）スレッドの番号を 1 つ取る。無ければ 0
    nonisolated(unsafe) public static var deadTidHook: (() -> Int32)? = nil
    /// ページが「動けなくなったスレッドがある」時に足す数（wasm のメモリの中。ページは場所を dv_dead_cell で知る）
    nonisolated(unsafe) public static let deadCell: UnsafeMutablePointer<Int32> = {
        let p = UnsafeMutablePointer<Int32>.allocate(capacity: 1); p.initialize(to: 0); return p
    }()
    /// 止まった時の手がかり（step56b）: 壊れたものを読んで止まりやすい所の直前に、何をしていたかを書いておく。
    /// wasm のメモリの中の 512 バイト。ページは場所を dv_crumb で知り、Worker が止まった時に読んでログに出す
    nonisolated(unsafe) public static let crumbBuf: UnsafeMutablePointer<UInt8> = {
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: 512); p.initialize(repeating: 0, count: 512); return p
    }()
    @inline(__always) public static func crumb(_ s: String) {
        var n = 0
        for b in s.utf8 { if n >= 510 { break }; crumbBuf[n] = b; n += 1 }
        crumbBuf[n] = 0
    }
    /// tid（Process.myTid）→ スレッド。主は pid と同じ 4242、ほかは 4242 + 番号
    func threadByTid(_ tid: Int32) -> JThread? {
        guard let s = sched else { return nil }
        let id = tid == 4242 ? 1 : tid - 4242
        s.lock(); defer { s.unlock() }
        return s.all.first { $0.id == id }
    }
    static var osThreadsAvailable: Bool {
        #if DEXVM_THREADS
        // スレッドありの wasm（dexvm-mt.wasm）: ページが Worker で動かす時だけ（dv_real_mt）
        return wasmThreads && !disableOSThreads
        #elseif canImport(Glibc) || canImport(Darwin)
        return !disableOSThreads
        #else
        return false
        #endif
    }

    func saveThread(_ t: JThread) {
        t.sp = sp; t.depth = depth; t.retP = retP; t.retR = retR; t.rInit = rInit
    }
    func loadThread(_ t: JThread) {
        p = t.p; r = t.r; frameBuf = t.frameBuf; stackSize = t.stackSize; rInit = t.rInit
        sp = t.sp; depth = t.depth; retP = t.retP; retR = t.retR
        stackFloor = t.stackFloor
        curThread = t
    }

    /// 鍵の順番を待って取る（mutex を持って呼ぶ。返る時も持っている）
    /// 主のスレッドと画面・音のスレッド（本物の Android で優先度の高いもの）は、普通のスレッドより先に鍵を取る。
    /// ただし自分から順番をゆずった時（yielding）は、待っている普通のスレッドを 1 本だけ先に動かす（普通のスレッドが止まりきらないように）
    private func takeTurn(_ s: Sched, _ t: JThread, yielding: Bool = false) {
        let t0 = nanoTime(); t.gilStart = t0
        defer { t.gilWaitNs &+= nanoTime() - t0; t.gilStart = 0 }
        if t.prio && VM.priorityTurns {
            let my = s.pNext; s.pNext += 1
            if yielding { s.prioAfter = max(s.prioAfter, s.serving + 1) }
            s.updateHint()
            while s.held || s.pServing != my || (s.serving < s.prioAfter && s.nextTicket > s.serving) { s.wait(realNanos: nil) }
            s.held = true; s.pServing += 1
            s.updateHint()
            return
        }
        let my = s.nextTicket; s.nextTicket += 1
        s.updateHint()
        while s.held || s.serving != my || (s.pNext > s.pServing && s.serving >= s.prioAfter) { s.wait(realNanos: nil) }
        s.held = true; s.serving += 1
        s.updateHint()
    }

    /// ほかに鍵を待っているスレッドがいれば、順番をゆずる（命令の途中の決まった所から呼ぶ）
    func gilYield() {
        guard let s = sched, s.waitingHint.pointee > 0, let t = curThread else { return }
        saveThread(t)
        s.lock()
        s.held = false
        s.broadcast()
        takeTurn(s, t, yielding: true)
        s.unlock()
        loadThread(t)
    }

    /// 今のスレッドを待たせる。cond が true になるか、deadline（Java の時計）を過ぎるまで。鍵は手放す。
    /// cond は「鍵が空いている時」にだけ見る（その時は誰も VM を書き換えていない）。返った時には鍵を持っている。
    /// 返ったあとで、条件をもう一度確かめること（ほかのスレッドが先に動いたかもしれない）
    @discardableResult
    func blockCurrent(deadline: Int64?, idleWakes: Bool = false, _ cond: () -> Bool) throws -> WakeReason {
        try withoutActuallyEscaping(cond) { c in try blockCurrentImpl(deadline: deadline, idleWakes: idleWakes, c) }
    }
    private func blockCurrentImpl(deadline: Int64?, idleWakes: Bool, _ cond: @escaping () -> Bool) throws -> WakeReason {
        guard let s = sched, let t = curThread else {
            throw VMFatal(description: "スレッドの仕組みが無いのに待とうとしました")
        }
        saveThread(t)
        let b0 = nanoTime(); t.blockStart = b0
        s.lock()
        s.held = false
        t.blocked = true; t.deadline = deadline; t.wakeCond = cond
        s.broadcast()
        var reason = WakeReason.condition
        while true {
            if !s.held {
                // 動けなくなったスレッドを片付ける（そのスレッドを join で待つ人が起きられるように）
                #if DEXVM_THREADS
                if VM.wasmThreads, dexvm_atomic_load(VM.deadCell) != s.deadSeen { reapDeadThreads(s) }
                #endif
                if cond() { reason = .condition; break }
                if let d = deadline, javaNanos() >= d { reason = .timeout; break }
                if idleWakes && (s.idle || s.external) { reason = .idle; break }
                // 誰も動いていない・鍵を待つ人もいない・全員が待っている
                if virtualTime && s.nextTicket == s.serving && s.pNext == s.pServing && s.all.allSatisfy({ $0.blocked && !($0.wakeCond?() ?? false) }) {
                    let now = javaNanos()
                    if let d = s.all.compactMap({ $0.deadline }).min() {
                        // 期限が過ぎた人がいれば起こして自分は待つ（ここで回り続けると鍵を離さない）
                        s.broadcast()
                        if d > now { clockSkew += d - now; continue }
                    } else if !s.idle {
                        s.idle = true
                        s.broadcast()
                        continue
                    }
                }
            } else if let d = deadline, javaNanos() >= d {
                // 期限が来た: ほかのスレッドが鍵を持って動き続けていても、鍵を待つ列に並ぶ（並べば、動いている方が
                // 一定の命令ごとに順番をゆずる）。前は鍵が空くまで気づかず、主のスレッドが忙しい間は sleep・期限つきの待ちが
                // いつまでも終わらなかった（本物の端末では OS が時間どおりに起こす）。条件は返ったあとで呼んだ側が確かめる
                reason = .timeout; break
            }
            if let d = deadline {
                s.wait(realNanos: max(1_000_000, d - javaNanos()))
            } else if VM.wasmThreads {
                // スレッドありの wasm: 「スレッドが動けなくなった」の知らせは、ほかのスレッドが動いて起こした時（broadcast）に見る。
                // step56 は 1 秒ごとに全員を起こしていた（スレッド 24 本なら 1 秒に 24 回）。動き方の時間が変わるので step56b でやめた。
                // 何も動いていない時のためだけに、30 秒に 1 回は起きる（条件はもう一度確かめる）
                s.wait(realNanos: 30_000_000_000)
            } else {
                s.wait(realNanos: nil)
            }
        }
        t.blocked = false; t.deadline = nil; t.wakeCond = nil
        if reason == .timeout { t.timeouts &+= 1; VM.timeoutWakes &+= 1 }
        if reason == .idle { s.idle = false; s.external = false }
        t.blockedNs &+= nanoTime() - b0; t.blockStart = 0
        takeTurn(s, t)
        let logs = s.reapLog; if !logs.isEmpty { s.reapLog = [] }
        s.unlock()
        loadThread(t)
        for l in logs { log(l) }
        return reason
    }

    /// ページが知らせた、動けなくなったスレッド（Worker を作れなかった・Worker が止まった）を、終わったことにする。
    /// s.mutex を持ち、鍵（GIL）は誰も持っていない時に呼ぶ（その時は誰も VM を書き換えていない。待つ条件を見るのと同じ）。
    /// Java のコードは動かさない: Thread.nativePeer を 0 にし（isAlive が false になる）、Thread.lock で待つ人（join）を起こすだけ。
    /// 動けなくなったスレッドが持っていた synchronized の鍵は、どれか分からないので戻せない（ログに出す）
    private func reapDeadThreads(_ s: Sched) {
        #if DEXVM_THREADS
        s.deadSeen = dexvm_atomic_load(VM.deadCell)
        #else
        s.deadSeen = VM.deadCell.pointee
        #endif
        guard let next = VM.deadTidHook else { return }
        var n = 0
        while n < 64 {
            let tid = next()
            if tid <= 0 { break }
            n += 1
            guard let t = s.all.first(where: { $0.wasiTid == tid }), t.id != 1 else {
                s.reapLog.append("動けなくなったスレッド（Worker 番号 \(tid)）は、もう終わっていました")
                continue
            }
            t.alive = false; t.status = 5
            if let o = t.obj {
                setFieldJ(o, "nativePeer", 0)
                if let lock = fieldR(o, "lock"), let m = lock.monitor {
                    for w in m.waiters { w.notified = true }
                    m.waiters.removeAll()
                }
            }
            s.all.removeAll { $0 === t }
            s.reapLog.append("Java のスレッド「\(t.name)」（Worker 番号 \(tid)）を終わったことにしました（Worker が動けなくなったため）。join で待っている所は起きます。" +
                             "このスレッドが synchronized で持っていた鍵があれば、戻せません")
        }
        if n > 0 { s.broadcast() }
    }

    /// 鍵（GIL）を手放して f を動かす（外の世界を待つ間。f の中では VM に触らないこと）。返る時には鍵を持っている
    public func withoutGIL<T>(_ f: () -> T) -> T {
        guard let s = sched, let t = curThread, VM.osThreadsAvailable else { return f() }
        saveThread(t)
        s.lock()
        s.held = false
        s.broadcast()
        s.unlock()
        let o0 = nanoTime(); t.outStart = o0
        let r = f()
        t.outsideNs &+= nanoTime() - o0; t.outStart = 0
        s.lock()
        takeTurn(s, t)
        s.unlock()
        loadThread(t)
        return r
    }

    /// 外（ページの出来事など）から、待っているスレッドを起こす。鍵を持っていなくても呼べる
    public func externalWake() {
        guard let s = sched else { return }
        s.lock(); s.external = true; s.broadcast(); s.unlock()
    }

    // MARK: - synchronized

    func monitorOf(_ o: VMObject) -> VMMonitor {
        if let m = o.monitor { return m }
        let m = VMMonitor(); o.monitor = m; return m
    }
    func monitorEnter(_ o: VMObject) throws {
        guard let t = curThread else { return }
        let m = monitorOf(o)
        if m.owner == nil { m.owner = t; m.count = 1; return }
        if m.owner === t { m.count += 1; return }
        m.contenders += 1
        defer { m.contenders -= 1 }
        let old = t.status
        t.status = 2
        while m.owner != nil { try blockCurrent(deadline: nil) { m.owner == nil } }
        t.status = old
        m.owner = t; m.count = 1
    }
    func monitorExit(_ o: VMObject) throws {
        guard let t = curThread else { return }
        let m = monitorOf(o)
        guard m.owner === t else {
            throw try makeThrow("Ljava/lang/IllegalMonitorStateException;", "did not lock monitor on object of type '\(o.cls.javaName)' before unlocking")
        }
        m.count -= 1
        if m.count == 0 {
            m.owner = nil
            // 取り合っているスレッドがいれば、すぐ順番をゆずる（同じスレッドが取り直し続けないように）
            if m.contenders > 0 { gilYieldAlways() }
        }
    }
    /// 鍵を待つ人がいなくても、待っているスレッドに条件を見せるため一度手放す
    func gilYieldAlways() {
        guard let s = sched, let t = curThread else { return }
        saveThread(t)
        s.lock()
        s.held = false
        s.broadcast()
        takeTurn(s, t, yielding: true)
        s.unlock()
        loadThread(t)
    }

    /// Object.wait（Thread.sleep もこれ）。ms・ns が両方 0 ならずっと
    func monitorWait(_ o: VMObject, ms: Int64, ns: Int32, sleeping: Bool = false) throws {
        guard let t = curThread else { return }
        let m = monitorOf(o)
        guard m.owner === t else {
            throw try makeThrow("Ljava/lang/IllegalMonitorStateException;", "object not locked by thread before wait()")
        }
        if ms < 0 || ns < 0 || ns > 999_999 { throw try makeThrow("Ljava/lang/IllegalArgumentException;", "timeout arguments out of range: ms=\(ms) ns=\(ns)") }
        if t.interrupted { t.interrupted = false; throw try makeThrow("Ljava/lang/InterruptedException;", nil) }
        if sleeping && ms == 0 && ns == 0 { return }
        let saved = m.count
        m.owner = nil; m.count = 0
        t.notified = false
        m.waiters.append(t)
        let timed = ms != 0 || ns != 0
        t.status = timed ? 4 : 3
        let deadline: Int64? = timed ? javaNanos() + ms.multipliedReportingOverflow(by: 1_000_000).partialValue + Int64(ns) : nil
        try blockCurrent(deadline: deadline) { t.notified || t.interrupted }
        m.waiters.removeAll { $0 === t }
        // 鍵を取り直す
        if m.owner != nil {
            t.status = 2
            m.contenders += 1
            while m.owner != nil { try blockCurrent(deadline: nil) { m.owner == nil } }
            m.contenders -= 1
        }
        m.owner = t; m.count = saved
        t.status = 1
        if t.interrupted { t.interrupted = false; throw try makeThrow("Ljava/lang/InterruptedException;", nil) }
    }
    func monitorNotify(_ o: VMObject, all: Bool) throws {
        guard let t = curThread else { return }
        let m = monitorOf(o)
        guard m.owner === t else {
            throw try makeThrow("Ljava/lang/IllegalMonitorStateException;", "object not locked by thread before notify()")
        }
        if all {
            for w in m.waiters { w.notified = true }
            m.waiters.removeAll()
        } else if !m.waiters.isEmpty {
            m.waiters.removeFirst().notified = true
        }
    }

    // MARK: - スレッドを作る・終わる

    func jthread(of o: VMObject?) -> JThread? {
        guard let o = o, let s = sched else { return nil }
        return s.all.first { $0.obj === o } ?? (curThread?.obj === o ? curThread : nil)
    }

    /// Thread.nativeCreate: OS のスレッドを作って Thread.run を動かす
    func spawnJavaThread(_ obj: VMObject, daemon: Bool) throws {
        guard let s = sched else { throw try makeThrow("Ljava/lang/OutOfMemoryError;", "thread creation unavailable") }
        nextThreadId += 1
        let name = (fieldR(obj, "name").flatMap { try? toJavaString($0) }) ?? "Thread-\(nextThreadId)"
        let t = JThread(id: nextThreadId, name: name, stackSize: 20_000)   // 2 万個（1 本 160KB×2。ネイティブのスタックの深さ約 950 段で先に足りなくなるので、これで足りる）
        t.obj = obj; t.daemon = daemon
        setFieldJ(obj, "nativePeer", Int64(t.id) << 4)
        s.lock(); s.all.append(t); s.unlock()
        #if canImport(Glibc) || canImport(Darwin) || DEXVM_THREADS
        let box = Unmanaged.passRetained(ThreadStart(vm: self, t: t))
        var attr = pthread_attr_t()
        pthread_attr_init(&attr)
        #if DEXVM_THREADS
        pthread_attr_setstacksize(&attr, Int(VM.threadStackBytes))    // wasm: スタックは同じメモリから取るので小さめ（深さは stackFloor で守る）
        #else
        pthread_attr_setstacksize(&attr, 64 << 20)   // Swift の呼び出しが深くなるので大きめ
        #endif
        #if canImport(Glibc)
        var tid = pthread_t()
        #else
        var tid: pthread_t? = nil
        #endif
        let rc = pthread_create(&tid, &attr, { arg in
            #if canImport(Glibc) || DEXVM_THREADS
            let st = Unmanaged<ThreadStart>.fromOpaque(arg!).takeRetainedValue()
            #else
            let st = Unmanaged<ThreadStart>.fromOpaque(arg).takeRetainedValue()
            #endif
            st.vm.threadMain(st.t)
            return nil
        }, box.toOpaque())
        pthread_attr_destroy(&attr)
        if rc != 0 {
            box.release()
            s.lock(); s.all.removeAll { $0 === t }; s.unlock()
            setFieldJ(obj, "nativePeer", 0)
            throw try makeThrow("Ljava/lang/OutOfMemoryError;", "pthread_create failed: \(rc)")
        }
        pthread_detach(tid)
        #if DEXVM_THREADS
        // このスレッドを動かす Worker の番号（ページが「動けなくなった」と知らせる時に使う）
        if let h = VM.spawnedTidHook { t.wasiTid = h() }
        #endif
        #endif
    }

    /// 新しい OS のスレッドの中身
    func threadMain(_ t: JThread) {
        #if DEXVM_THREADS
        do {
            var top = 0
            let a = withUnsafeMutablePointer(to: &top) { UInt(bitPattern: $0) }
            t.stackFloor = a &- (VM.threadStackBytes - VM.stackMargin)
        }
        #endif
        #if STACKPROBE
        var top = 0
        t.stackTop = withUnsafeMutablePointer(to: &top) { UInt(bitPattern: $0) }
        defer { log("[stackprobe] \(t.name): 影のスタック \((t.stackTop &- t.stackLow) / 1024) KB・レジスタ \(t.maxSp)") }
        #endif
        guard let s = sched else { return }
        s.lock()
        takeTurn(s, t)
        s.unlock()
        loadThread(t)
        if let o = t.obj {
            do {
                try invokeVirtual(o, "run()V")
            } catch let e as JavaThrow {
                // 本物: Thread.dispatchUncaughtException（係が無ければ ThreadGroup → ログ）
                do { try invokeVirtual(o, "dispatchUncaughtException(Ljava/lang/Throwable;)V", args: [.ref(e.obj)]) }
                catch { log("スレッド \(t.name) で受け止められなかった例外: " + throwableText(e.obj)) }
            } catch {
                log("スレッド \(t.name) が止まりました: \(error)")
            }
            // 終わり: ThreadGroup から外す・nativePeer = 0・join を待つ人を起こす
            _ = try? invokeVirtual(o, "exit()V")
            setFieldJ(o, "nativePeer", 0)
            t.alive = false; t.status = 5
            if let lock = fieldR(o, "lock") {
                do {
                    try monitorEnter(lock)
                    try monitorNotify(lock, all: true)
                    try monitorExit(lock)
                } catch {}
            }
        }
        saveThread(t)
        s.lock()
        s.all.removeAll { $0 === t }
        s.held = false
        s.broadcast()
        s.unlock()
        t.retR = nil
        t.free()
    }

    /// 主のスレッドの用意（VM を作った時の、今のスレッド）
    func setupMainThread() {
        guard sched == nil else { return }
        let s = Sched()
        let t = JThread(main: self)
        sched = s
        s.all = [t]
        curThread = t
    }

    /// 主のスレッドの java.lang.Thread（本物: Runtime が起動の時に Thread(mainThreadGroup, "main", 5, false) を作る）
    func mainThreadPeer(_ t: JThread) throws -> VMObject {
        if let o = t.obj { return o }
        let tc = try findClass("Ljava/lang/Thread;")
        let o = newObject(tc)
        t.obj = o
        setFieldJ(o, "nativePeer", Int64(t.id) << 4)
        let gc = try findClass("Ljava/lang/ThreadGroup;"); try ensureInit(gc)
        let group = try staticR("Ljava/lang/ThreadGroup;", "mainThreadGroup")
        try ensureInit(tc)
        _ = try invoke(tc.findMethod("<init>(Ljava/lang/ThreadGroup;Ljava/lang/String;IZ)V")!, args: [.ref(o), .ref(group), .ref(str(t.name)), .int(5), .int(0)])
        return o
    }
}

final class ThreadStart {
    let vm: VM; let t: JThread
    init(vm: VM, t: JThread) { self.vm = vm; self.t = t }
}

extension VM {
    /// 本物の java.lang.Thread・Object・Unsafe の待ち合わせの native（OS のスレッドを使う時）
    func installRealThreads() {
        guard VM.osThreadsAvailable else { return }
        setupMainThread()
        // 自作の Thread をやめて、本物（libcore）の Thread を使う。自作のメソッドは natives に移さない
        if let c = classes.removeValue(forKey: "Ljava/lang/Thread;") { adoptedOld["Ljava/lang/Thread;"] = c }
        let T = "Ljava/lang/Thread;"
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives[c, default: [:]][sig] = f }
        func cur(_ vm: VM) throws -> VMObject { try vm.mainThreadPeer(vm.curThread!) }

        n(T, "currentThread()Ljava/lang/Thread;") { vm, _ in vm.ret(try cur(vm)) }
        n(T, "currentCarrierThread()Ljava/lang/Thread;") { vm, _ in vm.ret(try cur(vm)) }
        n(T, "setCurrentThreadNative(Ljava/lang/Thread;)V") { vm, a in vm.curThread?.obj = vm.aR(a, 0) }
        n(T, "nativeCreate(Ljava/lang/Thread;JZ)V") { vm, a in
            let o = try vm.nn(vm.aR(a, 0))
            if let f = o.cls.findField("nativePeer"), o.fp[f.slot] != 0 { throw try vm.makeThrow("Ljava/lang/IllegalThreadStateException;", "Thread already started") }
            try vm.spawnJavaThread(o, daemon: vm.aI(a, 3) != 0)
        }
        n(T, "nativeGetStatus(Z)I") { vm, a in
            let o = try vm.nn(vm.aR(a, 0))
            if let t = vm.jthread(of: o), t.alive { vm.ret(t.status); return }
            vm.ret(Int32(vm.aI(a, 1) == 0 ? 0 : 5))
        }
        n(T, "interrupt0()V") { vm, a in
            let o = try vm.nn(vm.aR(a, 0))
            if let t = vm.jthread(of: o) { t.interrupted = true }
        }
        n(T, "isInterrupted()Z") { vm, a in vm.ret(vm.jthread(of: try vm.nn(vm.aR(a, 0)))?.interrupted ?? false) }
        n(T, "interrupted()Z") { vm, _ in
            let t = vm.curThread!
            let v = t.interrupted; t.interrupted = false
            vm.ret(v)
        }
        n(T, "holdsLock(Ljava/lang/Object;)Z") { vm, a in
            let o = try vm.nn(vm.aR(a, 0))
            vm.ret(o.monitor?.owner === vm.curThread)
        }
        n(T, "sleep(Ljava/lang/Object;JI)V") { vm, a in
            try vm.monitorWait(try vm.nn(vm.aR(a, 0)), ms: vm.aJ(a, 1), ns: vm.aI(a, 3), sleeping: true)
        }
        n(T, "yield0()V") { vm, _ in vm.gilYieldAlways() }
        n(T, "setNativeName(Ljava/lang/String;)V") { vm, a in
            if let o = vm.aR(a, 0), let t = vm.jthread(of: o), let s = vm.aR(a, 1) { t.name = (try? vm.toJavaString(s)) ?? t.name }
        }
        n(T, "setPriority0(II)V") { _, _ in }
        n(T, "setNiceness0(I)I") { vm, _ in vm.ret(Int32(0)) }
        // 本物の表（art/runtime/thread_android.cc の kNiceValues）
        let nice: [Int32] = [19, 16, 13, 10, 0, -2, -4, -5, -6, -8]
        n(T, "nicenessForPriority(I)I") { vm, a in
            let p = Int(min(10, max(1, vm.aI(a, 0))))
            vm.ret(nice[p - 1])
        }
        n(T, "priorityForNiceness(I)I") { vm, a in
            let v = vm.aI(a, 0)
            var best = 5
            for (i, x) in nice.enumerated() where v >= x { best = i + 1; break }
            vm.ret(Int32(best))
        }
        n(T, "acquireThinLockId()I") { vm, _ in vm.nextThreadId += 1; vm.ret(vm.nextThreadId) }
        n(T, "releaseThinLockId(I)V") { _, _ in }
        n(T, "parkVirtualInternal(Ldalvik/system/VirtualThreadContext;Ldalvik/system/VirtualThreadParkedStates;Ldalvik/system/VirtualThreadParkingError;)V") { vm, _ in
            throw try vm.makeThrow("Ljava/lang/UnsupportedOperationException;", "Virtual Thread isn't supported.")
        }

        // Object.wait・notify（Object は自作のクラスなので、そのメソッドを入れ替える）
        if let oc = classes["Ljava/lang/Object;"] {
            func put(_ key: String, _ f: @escaping NativeFn) { if let m = oc.methods[key] { m.native = f } }
            put("wait()V") { vm, a in try vm.monitorWait(try vm.nn(vm.aR(a, 0)), ms: 0, ns: 0) }
            put("wait(J)V") { vm, a in try vm.monitorWait(try vm.nn(vm.aR(a, 0)), ms: vm.aJ(a, 1), ns: 0) }
            put("wait(JI)V") { vm, a in try vm.monitorWait(try vm.nn(vm.aR(a, 0)), ms: vm.aJ(a, 1), ns: vm.aI(a, 3)) }
            put("notify()V") { vm, a in try vm.monitorNotify(try vm.nn(vm.aR(a, 0)), all: false) }
            put("notifyAll()V") { vm, a in try vm.monitorNotify(try vm.nn(vm.aR(a, 0)), all: true) }
        }

        // LockSupport の土台（Unsafe.park・unpark）
        let park: NativeFn = { vm, a in
            let t = vm.curThread!
            if t.permit { t.permit = false; return }
            if t.interrupted { return }
            let absolute = vm.aI(a, 1) != 0, time = vm.aJ(a, 2)
            var deadline: Int64? = nil
            if absolute {
                let ns = (time - vm.currentMillis()) * 1_000_000
                if ns <= 0 { return }
                deadline = vm.javaNanos() + ns
            } else if time > 0 {
                deadline = vm.javaNanos() + time
            } else if time < 0 { return }
            t.status = deadline == nil ? 3 : 4
            try vm.blockCurrent(deadline: deadline) { t.permit || t.interrupted }
            t.status = 1
            t.permit = false
        }
        let unpark: NativeFn = { vm, a in
            guard let o = vm.aR(a, 1), let t = vm.jthread(of: o) else { return }
            t.permit = true
        }
        for u in ["Ljdk/internal/misc/Unsafe;", "Lsun/misc/Unsafe;"] {
            n(u, "park(ZJ)V", park)
            n(u, "unpark(Ljava/lang/Object;)V", unpark)
        }
    }
}

// MARK: - 前の仮のやり方（OS のスレッドが無い所）

extension VM {
    /// start() されたスレッドを 1 つ動かす（あれば true）
    func runOneRealThread() throws -> Bool {
        guard pumpDepth < 24, !realThreads.isEmpty else { return false }
        let th = realThreads.removeFirst()
        threadStack.append(th)
        pumpDepth += 1
        defer { pumpDepth -= 1; threadStack.removeLast(); if let f = th.cls.findField("started") { th.fp[f.slot] = 2 } }
        do {
            try invokeVirtual(th, "run()V")
        } catch let e as JavaThrow where throwableText(e.obj).contains("(single thread") {
            // スレッドが 1 本しか無いための DexVM の限り（アプリのせいではない）: アプリは終わらせず、このスレッドだけ終わる
            log("スレッド \((try? toJavaString(th.fr[1] ?? str("?"))) ?? "?") はスレッドなしの版では続けられないので、そこで終わりにしました: " + throwableText(e.obj))
        } catch let e as JavaThrow {
            // 本物: Thread.dispatchUncaughtException → 係（KillApplicationHandler ならアプリが終わる。ProcessExit は外へ）
            do { try invokeVirtual(th, "dispatchUncaughtException(Ljava/lang/Throwable;)V", args: [.ref(e.obj)]) }
            catch let x as JavaThrow {
                log("スレッド \((try? toJavaString(th.fr[1] ?? str("?"))) ?? "?") で受け止められなかった例外: " + throwableText(e.obj)
                    + "（係も例外: " + throwableText(x.obj) + "）")
            }
        } catch is ThreadBlocked {
            log("スレッド \((try? toJavaString(th.fr[1] ?? str("?"))) ?? "?") はずっと待つに入ったので、そこで終わりにしました（スレッドは 1 本）")
        }
        return true
    }
}

extension VM {
    /// 生きているスレッドを名前ごとに数える（数字は # にまとめる）。Worker はスレッド 1 本に 1 つ
    func threadLine() -> String {
        guard let s = sched else { return "" }
        func key(_ n: String) -> String {
            var k = "", lastDigit = false
            for ch in n.prefix(40) {
                if ch.isNumber { if !lastDigit { k.append("#") }; lastDigit = true } else { k.append(ch); lastDigit = false }
            }
            return k
        }
        func short(_ m: VMMethod) -> String {
            let c = m.owner.name.split(separator: "/").last.map { String($0.filter { $0 != ";" }) } ?? ""
            return c + "." + m.name
        }
        var by: [String: (Int, Int)] = [:]   // 名前 → (数, 待っている数)
        var whereBy: [String: String] = [:]  // 名前 → 待っている 1 本の、呼び出しの上の方 3 つ
        var busy: [(String, Int)] = []        // 前の記録から期限で起きた回数（多いスレッド）
        var use: [(String, Int64, Int64, Int64, Int64, Bool)] = []   // 名前・動いた・鍵待ち・待ち合わせ・外（ms）・主か
        let nowNs = nanoTime()
        s.lock()
        let n = s.all.count
        for t in s.all {
            let k = key(t.name), waiting = t.status == 3 || t.status == 4
            let v = by[k] ?? (0, 0)
            by[k] = (v.0 + 1, v.1 + (waiting ? 1 : 0))
            let dt = t.timeouts &- t.timeoutsLogged
            t.timeoutsLogged = t.timeouts
            if dt > 0 { busy.append((t.name, dt)) }
            // 最中のものは今までの分を足して数える（終わった時に全部が足されるので、次の記録では差が正しくなる）
            func part(_ st: Int64) -> Int64 { st > 0 && st <= nowNs ? nowNs - st : 0 }
            let cg = t.gilWaitNs + part(t.gilStart), cb = t.blockedNs + part(t.blockStart), co = t.outsideNs + part(t.outStart)
            if t.loggedAt == 0 { t.loggedAt = nowNs } else {
                let wall = nowNs - t.loggedAt
                let g = cg - t.loggedGil, b = cb - t.loggedBlocked, o = co - t.loggedOutside
                let run = max(0, wall - g - b - o)
                use.append((t.name, run / 1_000_000, g / 1_000_000, b / 1_000_000, o / 1_000_000, t === s.all.first))
                t.loggedAt = nowNs
            }
            t.loggedGil = cg; t.loggedBlocked = cb; t.loggedOutside = co
            if waiting, whereBy[k] == nil, t !== curThread, t.depth > 0 {
                let d = min(t.depth, 2600)
                let fs: [VMMethod] = (max(0, d - 3)..<d).reversed().compactMap { t.frameBuf[$0]?.takeUnretainedValue() }
                var w: String = fs.map(short).joined(separator: " ← ")
                w += "（期限で起きた \(t.timeouts) 回"
                if let dl = t.deadline { let ms: Int64 = (dl - javaNanos()) / 1_000_000; w += "・あと \(ms) ms）" } else { w += "・期限なし）" }
                whereBy[k] = w
            }
        }
        s.unlock()
        let top = by.sorted { $0.value.0 > $1.value.0 }.prefix(16)
        var out = "[mem] スレッド \(n) 本（期限で起きた \(VM.timeoutWakes) 回・プールの待ち時間を縮めた \(VM.keepAliveShortened) 個・暇なら終わるようにしたプール \(VM.coreTimeOuts) 個）（名前ごと・待っている数）: " + top.map { "\($0.key)×\($0.value.0)（\($0.value.1)）" }.joined(separator: "・")
        let waits = top.filter { $0.value.1 > 0 }.prefix(6).compactMap { e in whereBy[e.key].map { "  " + e.key + ": " + $0 } }
        if !waits.isEmpty { out += "\n[mem] 待っている所:\n" + waits.joined(separator: "\n") }
        let many = busy.sorted { $0.1 > $1.1 }.prefix(5)
        if !many.isEmpty {
            let parts: [String] = many.map { "\($0.0) \($0.1) 回" }
            out += "\n[mem] 前の記録から期限で起きた回数の多いスレッド: " + parts.joined(separator: "・")
        }
        // 時間の使い方: 主のスレッドと、よく動いたほかのスレッド 4 本（「動いた」は Java を実行していた時間。ページへの往復もここに入る）
        if let m = use.first(where: { $0.5 }) {
            func fmt(_ u: (String, Int64, Int64, Int64, Int64, Bool)) -> String { "\(u.0) 動いた \(u.1)・鍵待ち \(u.2)・待ち合わせ \(u.3)・外 \(u.4)" }
            let others = use.filter { !$0.5 }.sorted { $0.1 > $1.1 }.prefix(4).filter { $0.1 > 0 }
            let allRun = use.reduce(Int64(0)) { $0 + $1.1 }
            out += "\n[mem] 前の記録からの時間の使い方（ms・全部のスレッドで動いた合計 \(allRun)）: " + fmt(m) + (others.isEmpty ? "" : " ／ " + others.map(fmt).joined(separator: " ／ "))
        }
        return out
    }
}

extension VM {
    /// 暇なスレッドが残る時間の上限（ナノ秒）。スレッド 1 本ごとに Worker（JS の世界 1 つ）が要るので、
    /// 仕事の無いスレッドは早く終わらせる。0 なら変えない（dexrun の KEEPALIVE=秒 で変えられる）
    public static var keepAliveCapNs: Int64 = 2_000_000_000
    static var keepAliveShortened = 0, timeoutWakes = 0, coreTimeOuts = 0
    /// 決まった数のスレッドのプールでも、暇な時間がこれを超えたらスレッドを終わらせる（0 なら残す。dexrun の COREIDLE=秒）
    public static var coreIdleNs: Int64 = 3_000_000_000

    /// 本物の ThreadPoolExecutor の作り方（ほかの作り方もここを通る）のあとで、keepAliveTime を短くする。
    /// OkHttp・Glide・Executors.newCachedThreadPool などは 60 秒で、使い終わったスレッドが 1 分残る
    func shortenKeepAlive(_ c: VMClass) {
        let key = "<init>(IIJLjava/util/concurrent/TimeUnit;Ljava/util/concurrent/BlockingQueue;Ljava/util/concurrent/ThreadFactory;Ljava/util/concurrent/RejectedExecutionHandler;)V"
        guard VM.keepAliveCapNs > 0, let orig = c.methods[key], orig.code != nil, let f = c.fields["keepAliveTime"], !f.isStatic else { return }
        let slot = f.slot
        let coreFlag = c.fields["allowCoreThreadTimeOut"].flatMap { $0.isStatic ? nil : $0.slot }
        let coreSlot = c.fields["corePoolSize"].map { $0.slot } ?? 0
        if coreFlag == nil || c.fields["corePoolSize"] == nil { log("ThreadPoolExecutor の欄が見つからないので、決まった数のスレッドは残したままにします") }
        c.methods[key] = VMMethod(name: orig.name, desc: orig.desc, owner: c, access: orig.access, code: nil, native: { vm, a in
            guard let me = vm.aR(a, 0) else { try vm.call(orig, argBase: a); return }
            try vm.call(orig, argBase: a)
            let cap = VM.keepAliveCapNs
            if me.fp[slot] > cap { me.fp[slot] = cap; VM.keepAliveShortened &+= 1 }
            // 決まった数のスレッドを持つプール（Room の arch_disk_io・Picasso・Rx など）は、仕事が無くても
            // スレッドがずっと残る。暇になったら終わらせて、次の仕事でまた作る（Worker の数を減らすため）
            if VM.coreIdleNs > 0, let a = coreFlag, me.fp[coreSlot] > 0, me.fp[a] == 0 {
                me.fp[a] = 1
                if me.fp[slot] < VM.coreIdleNs { me.fp[slot] = VM.coreIdleNs }
                VM.coreTimeOuts &+= 1
            }
        }, dex: orig.dex)
    }
}
