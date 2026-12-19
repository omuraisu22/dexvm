package java.util.concurrent;

import java.util.*;

/**
 * DexVM 版。スレッドは 1 本だけなので、仕事は Handler で「今の出来事のあと」に順番に動かす。
 * 作り方（コンストラクタ）と設定のメソッドは本物と同じ形にしてある
 */
public class ThreadPoolExecutor extends AbstractExecutorService {
    private int core, max; private long keepNs; private boolean coreTimeout;
    private final BlockingQueue<Runnable> queue;
    private ThreadFactory factory;
    private RejectedExecutionHandler handler;
    private boolean shut, terminated;
    private int active; private long done, submitted;
    private final android.os.Handler h = new android.os.Handler();

    public ThreadPoolExecutor(int c, int m, long k, TimeUnit u, BlockingQueue<Runnable> q) { this(c, m, k, u, q, Executors.defaultThreadFactory(), new AbortPolicy()); }
    public ThreadPoolExecutor(int c, int m, long k, TimeUnit u, BlockingQueue<Runnable> q, ThreadFactory f) { this(c, m, k, u, q, f, new AbortPolicy()); }
    public ThreadPoolExecutor(int c, int m, long k, TimeUnit u, BlockingQueue<Runnable> q, RejectedExecutionHandler r) { this(c, m, k, u, q, Executors.defaultThreadFactory(), r); }
    public ThreadPoolExecutor(int c, int m, long k, TimeUnit u, BlockingQueue<Runnable> q, ThreadFactory f, RejectedExecutionHandler r) {
        if (c < 0 || m <= 0 || m < c || k < 0) throw new IllegalArgumentException();
        if (q == null || f == null || r == null) throw new NullPointerException();
        core = c; max = m; keepNs = u.toNanos(k); queue = q; factory = f; handler = r;
    }

    public void execute(final Runnable r) {
        if (r == null) throw new NullPointerException();
        if (shut) { handler.rejectedExecution(r, this); return; }
        submitted++;
        h.post(new Runnable() { public void run() { runTask(r); } });
    }
    final void runTask(final Runnable r) {
        dexvm.Host.runAs(null, new Runnable() { public void run() { runTask0(r); } });
    }
    private void runTask0(Runnable r) {
        Thread t = Thread.currentThread();
        active++;
        Throwable err = null;
        try {
            beforeExecute(t, r);
            try { r.run(); } catch (RuntimeException e) { err = e; throw e; } catch (Error e) { err = e; throw e; }
            finally { afterExecute(r, err); }
        } finally { active--; done++; }
    }
    protected void beforeExecute(Thread t, Runnable r) {}
    protected void afterExecute(Runnable r, Throwable t) {}
    protected void terminated() {}

    public void shutdown() { if (!shut) { shut = true; terminated = true; terminated(); } }
    public List<Runnable> shutdownNow() { shutdown(); return new ArrayList<>(); }
    public boolean isShutdown() { return shut; }
    public boolean isTerminating() { return false; }
    public boolean isTerminated() { return terminated; }
    public boolean awaitTermination(long t, TimeUnit u) { return terminated; }
    protected void finalize() {}

    public void setThreadFactory(ThreadFactory f) { if (f == null) throw new NullPointerException(); factory = f; }
    public ThreadFactory getThreadFactory() { return factory; }
    public void setRejectedExecutionHandler(RejectedExecutionHandler r) { if (r == null) throw new NullPointerException(); handler = r; }
    public RejectedExecutionHandler getRejectedExecutionHandler() { return handler; }
    public void setCorePoolSize(int c) { core = c; }
    public int getCorePoolSize() { return core; }
    public boolean prestartCoreThread() { return false; }
    public int prestartAllCoreThreads() { return 0; }
    public boolean allowsCoreThreadTimeOut() { return coreTimeout; }
    public void allowCoreThreadTimeOut(boolean v) { coreTimeout = v; }
    public void setMaximumPoolSize(int m) { max = m; }
    public int getMaximumPoolSize() { return max; }
    public void setKeepAliveTime(long t, TimeUnit u) { keepNs = u.toNanos(t); }
    public long getKeepAliveTime(TimeUnit u) { return u.convert(keepNs, TimeUnit.NANOSECONDS); }
    public BlockingQueue<Runnable> getQueue() { return queue; }
    public boolean remove(Runnable t) { return false; }
    public void purge() {}
    public int getPoolSize() { return active > 0 ? 1 : 0; }
    public int getActiveCount() { return active; }
    public int getLargestPoolSize() { return 1; }
    public long getTaskCount() { return submitted; }
    public long getCompletedTaskCount() { return done; }
    public String toString() { return super.toString() + "[DexVM, tasks = " + submitted + ", completed = " + done + "]"; }

    public static class CallerRunsPolicy implements RejectedExecutionHandler {
        public CallerRunsPolicy() {}
        public void rejectedExecution(Runnable r, ThreadPoolExecutor e) { if (!e.isShutdown()) r.run(); }
    }
    public static class AbortPolicy implements RejectedExecutionHandler {
        public AbortPolicy() {}
        public void rejectedExecution(Runnable r, ThreadPoolExecutor e) { throw new RejectedExecutionException("Task " + r + " rejected from " + e); }
    }
    public static class DiscardPolicy implements RejectedExecutionHandler {
        public DiscardPolicy() {}
        public void rejectedExecution(Runnable r, ThreadPoolExecutor e) {}
    }
    public static class DiscardOldestPolicy implements RejectedExecutionHandler {
        public DiscardOldestPolicy() {}
        public void rejectedExecution(Runnable r, ThreadPoolExecutor e) {}
    }
}
