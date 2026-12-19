package dexvm;

import java.util.*;
import java.util.concurrent.*;

/**
 * DexVM にはスレッドが 1 本しかないので、仕事は「今の出来事のあと」に順番に動かす（Handler と同じ）。
 * Executors.newFixedThreadPool などはこれを返す
 */
public class LoopExecutor extends AbstractExecutorService implements ScheduledExecutorService {
    private boolean shut;
    private final android.os.Handler h = new android.os.Handler();

    public void execute(Runnable r) {
        if (shut) throw new RejectedExecutionException("shutdown");
        h.post(w(r));
    }
    /** 裏のスレッドとして動かす */
    public static Runnable w(final Runnable r) { return new Runnable() { public void run() { Host.runAs(null, r); } }; }
    public void shutdown() { shut = true; }
    public List<Runnable> shutdownNow() { shut = true; return new ArrayList<>(); }
    public boolean isShutdown() { return shut; }
    public boolean isTerminated() { return shut; }
    public boolean awaitTermination(long t, TimeUnit u) { return true; }

    static final class Task<V> extends FutureTask<V> implements ScheduledFuture<V> {
        final long at; final long period; final LoopExecutor ex;
        Task(Callable<V> c, long at, long period, LoopExecutor ex) { super(c); this.at = at; this.period = period; this.ex = ex; }
        Task(Runnable r, long at, long period, LoopExecutor ex) { super(r, null); this.at = at; this.period = period; this.ex = ex; }
        public long getDelay(TimeUnit u) { return u.convert(at - System.currentTimeMillis(), TimeUnit.MILLISECONDS); }
        public int compareTo(Delayed o) { return Long.compare(getDelay(TimeUnit.MILLISECONDS), o.getDelay(TimeUnit.MILLISECONDS)); }
        public boolean isPeriodic() { return period != 0; }
        public void run() {
            if (period == 0) { super.run(); return; }
            if (runAndReset() && !ex.shut) ex.h.postDelayed(w(this), Math.abs(period));
        }
    }
    public ScheduledFuture<?> schedule(Runnable r, long d, TimeUnit u) {
        long ms = u.toMillis(d); Task<Void> t = new Task<>(r, System.currentTimeMillis() + ms, 0, this); h.postDelayed(w(t), ms); return t;
    }
    public <V> ScheduledFuture<V> schedule(Callable<V> c, long d, TimeUnit u) {
        long ms = u.toMillis(d); Task<V> t = new Task<>(c, System.currentTimeMillis() + ms, 0, this); h.postDelayed(w(t), ms); return t;
    }
    public ScheduledFuture<?> scheduleAtFixedRate(Runnable r, long d, long p, TimeUnit u) {
        long ms = u.toMillis(d); Task<Void> t = new Task<>(r, System.currentTimeMillis() + ms, Math.max(1, u.toMillis(p)), this); h.postDelayed(w(t), ms); return t;
    }
    public ScheduledFuture<?> scheduleWithFixedDelay(Runnable r, long d, long p, TimeUnit u) {
        return scheduleAtFixedRate(r, d, p, u);
    }
}
