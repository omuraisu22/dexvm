package java.util.concurrent;

import dexvm.LoopExecutor;

/** DexVM 版。スレッドの代わりに LoopExecutor（出来事のあとに順番に動かす）を返す */
public class Executors {
    private Executors() {}
    public static ExecutorService newFixedThreadPool(int n) { return new LoopExecutor(); }
    public static ExecutorService newFixedThreadPool(int n, ThreadFactory f) { return new LoopExecutor(); }
    public static ExecutorService newWorkStealingPool() { return new LoopExecutor(); }
    public static ExecutorService newWorkStealingPool(int n) { return new LoopExecutor(); }
    public static ExecutorService newSingleThreadExecutor() { return new LoopExecutor(); }
    public static ExecutorService newSingleThreadExecutor(ThreadFactory f) { return new LoopExecutor(); }
    public static ExecutorService newCachedThreadPool() { return new LoopExecutor(); }
    public static ExecutorService newCachedThreadPool(ThreadFactory f) { return new LoopExecutor(); }
    public static ExecutorService newVirtualThreadPerTaskExecutor() { return new LoopExecutor(); }
    public static ExecutorService newThreadPerTaskExecutor(ThreadFactory f) { return new LoopExecutor(); }
    public static ScheduledExecutorService newSingleThreadScheduledExecutor() { return new LoopExecutor(); }
    public static ScheduledExecutorService newSingleThreadScheduledExecutor(ThreadFactory f) { return new LoopExecutor(); }
    public static ScheduledExecutorService newScheduledThreadPool(int n) { return new LoopExecutor(); }
    public static ScheduledExecutorService newScheduledThreadPool(int n, ThreadFactory f) { return new LoopExecutor(); }
    public static ExecutorService unconfigurableExecutorService(ExecutorService e) { return e; }
    public static ScheduledExecutorService unconfigurableScheduledExecutorService(ScheduledExecutorService e) { return e; }
    public static ThreadFactory defaultThreadFactory() { return new ThreadFactory() { public Thread newThread(Runnable r) { return new Thread(r); } }; }
    public static ThreadFactory privilegedThreadFactory() { return defaultThreadFactory(); }
    public static <T> Callable<T> callable(final Runnable r, final T result) { return new Callable<T>() { public T call() { r.run(); return result; } }; }
    public static Callable<Object> callable(Runnable r) { return callable(r, null); }
    public static <T> Callable<T> privilegedCallable(Callable<T> c) { return c; }
    public static <T> Callable<T> privilegedCallableUsingCurrentClassLoader(Callable<T> c) { return c; }
}
