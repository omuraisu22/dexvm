package java.util.concurrent;

/** DexVM 版。決まった時間のあとに Handler で動かす */
public class ScheduledThreadPoolExecutor extends ThreadPoolExecutor implements ScheduledExecutorService {
    private final android.os.Handler h = new android.os.Handler();
    private boolean removeOnCancel, contPeriodic, execDelayed = true;

    public ScheduledThreadPoolExecutor(int c) { super(c, Integer.MAX_VALUE, 10, TimeUnit.MILLISECONDS, new dexvm.LoopQueue<Runnable>()); }
    public ScheduledThreadPoolExecutor(int c, ThreadFactory f) { super(c, Integer.MAX_VALUE, 10, TimeUnit.MILLISECONDS, new dexvm.LoopQueue<Runnable>(), f); }
    public ScheduledThreadPoolExecutor(int c, RejectedExecutionHandler r) { super(c, Integer.MAX_VALUE, 10, TimeUnit.MILLISECONDS, new dexvm.LoopQueue<Runnable>(), r); }
    public ScheduledThreadPoolExecutor(int c, ThreadFactory f, RejectedExecutionHandler r) { super(c, Integer.MAX_VALUE, 10, TimeUnit.MILLISECONDS, new dexvm.LoopQueue<Runnable>(), f, r); }

    final class Task<V> extends FutureTask<V> implements RunnableScheduledFuture<V> {
        long at; final long period;
        Task(Callable<V> c, long at, long period) { super(c); this.at = at; this.period = period; }
        Task(Runnable r, long at, long period) { super(r, null); this.at = at; this.period = period; }
        public long getDelay(TimeUnit u) { return u.convert(at - System.currentTimeMillis(), TimeUnit.MILLISECONDS); }
        public int compareTo(Delayed o) { return Long.compare(getDelay(TimeUnit.MILLISECONDS), o.getDelay(TimeUnit.MILLISECONDS)); }
        public boolean isPeriodic() { return period != 0; }
        public boolean cancel(boolean b) { h.removeCallbacks(this); return super.cancel(b); }
        public void run() {
            if (isShutdown() && !(isPeriodic() ? contPeriodic : execDelayed)) { cancel(false); return; }
            if (period == 0) { runTask(new Runnable() { public void run() { Task.super.run(); } }); return; }
            final boolean[] ok = new boolean[1];
            runTask(new Runnable() { public void run() { ok[0] = runAndReset(); } });
            if (ok[0] && !isShutdown()) {
                long p = period > 0 ? period : -period;
                at = System.currentTimeMillis() + p;
                h.postDelayed(this, p);
            }
        }
    }
    private <V> Task<V> post(Task<V> t, long ms) {
        if (isShutdown()) { getRejectedExecutionHandler().rejectedExecution(t, this); return t; }
        h.postDelayed(t, Math.max(0, ms)); return t;
    }
    protected <V> RunnableScheduledFuture<V> decorateTask(Runnable r, RunnableScheduledFuture<V> t) { return t; }
    protected <V> RunnableScheduledFuture<V> decorateTask(Callable<V> c, RunnableScheduledFuture<V> t) { return t; }

    public ScheduledFuture<?> schedule(Runnable r, long d, TimeUnit u) { long ms = u.toMillis(d); return post(new Task<Void>(r, System.currentTimeMillis() + ms, 0), ms); }
    public <V> ScheduledFuture<V> schedule(Callable<V> c, long d, TimeUnit u) { long ms = u.toMillis(d); return post(new Task<V>(c, System.currentTimeMillis() + ms, 0), ms); }
    public ScheduledFuture<?> scheduleAtFixedRate(Runnable r, long d, long p, TimeUnit u) {
        if (p <= 0) throw new IllegalArgumentException();
        long ms = u.toMillis(d); return post(new Task<Void>(r, System.currentTimeMillis() + ms, Math.max(1, u.toMillis(p))), ms);
    }
    public ScheduledFuture<?> scheduleWithFixedDelay(Runnable r, long d, long p, TimeUnit u) {
        if (p <= 0) throw new IllegalArgumentException();
        long ms = u.toMillis(d); return post(new Task<Void>(r, System.currentTimeMillis() + ms, -Math.max(1, u.toMillis(p))), ms);
    }
    public void execute(Runnable r) { schedule(r, 0, TimeUnit.NANOSECONDS); }
    public Future<?> submit(Runnable r) { return schedule(r, 0, TimeUnit.NANOSECONDS); }
    public <T> Future<T> submit(Runnable r, T v) { return schedule(Executors.callable(r, v), 0, TimeUnit.NANOSECONDS); }
    public <T> Future<T> submit(Callable<T> c) { return schedule(c, 0, TimeUnit.NANOSECONDS); }
    public void setContinueExistingPeriodicTasksAfterShutdownPolicy(boolean v) { contPeriodic = v; }
    public boolean getContinueExistingPeriodicTasksAfterShutdownPolicy() { return contPeriodic; }
    public void setExecuteExistingDelayedTasksAfterShutdownPolicy(boolean v) { execDelayed = v; }
    public boolean getExecuteExistingDelayedTasksAfterShutdownPolicy() { return execDelayed; }
    public void setRemoveOnCancelPolicy(boolean v) { removeOnCancel = v; }
    public boolean getRemoveOnCancelPolicy() { return removeOnCancel; }
    public BlockingQueue<Runnable> getQueue() { return super.getQueue(); }
}
