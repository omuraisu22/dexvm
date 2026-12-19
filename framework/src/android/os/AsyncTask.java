package android.os;

import java.util.ArrayDeque;
import java.util.concurrent.Callable;
import java.util.concurrent.CancellationException;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.Executor;
import java.util.concurrent.Executors;
import java.util.concurrent.FutureTask;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.concurrent.atomic.AtomicBoolean;

/** 本物と同じ流れ: onPreExecute（主）→ doInBackground（裏）→ onProgressUpdate / onPostExecute か onCancelled（主） */
public abstract class AsyncTask<Params, Progress, Result> {
    public enum Status { PENDING, RUNNING, FINISHED }
    public static final Executor THREAD_POOL_EXECUTOR = Executors.newCachedThreadPool();
    public static final Executor SERIAL_EXECUTOR = new SerialExecutor();
    private static volatile Executor sDefaultExecutor = SERIAL_EXECUTOR;
    private static final Handler sMain = new Handler(Looper.getMainLooper());

    private static class SerialExecutor implements Executor {
        final ArrayDeque<Runnable> tasks = new ArrayDeque<>();
        Runnable active;
        public synchronized void execute(final Runnable r) {
            tasks.offer(new Runnable() { public void run() { try { r.run(); } finally { scheduleNext(); } } });
            if (active == null) scheduleNext();
        }
        protected synchronized void scheduleNext() { if ((active = tasks.poll()) != null) THREAD_POOL_EXECUTOR.execute(active); }
    }

    private volatile Status mStatus = Status.PENDING;
    private final AtomicBoolean mCancelled = new AtomicBoolean();
    private final AtomicBoolean mTaskInvoked = new AtomicBoolean();
    private Params[] mParams;
    private final FutureTask<Result> mFuture;

    public AsyncTask() { this((Looper) null); }
    public AsyncTask(Handler h) { this((Looper) null); }
    public AsyncTask(Looper l) {
        mFuture = new FutureTask<Result>(new Callable<Result>() {
            public Result call() throws Exception {
                mTaskInvoked.set(true);
                Result r = null;
                try { r = doInBackground(mParams); }
                catch (Throwable t) { mCancelled.set(true); throw t; }
                finally { postResult(r); }
                return r;
            }
        }) {
            @Override protected void done() {
                try { postResultIfNotInvoked(get()); }
                catch (InterruptedException e) { }
                catch (ExecutionException e) { throw new RuntimeException("An error occurred while executing doInBackground()", e.getCause()); }
                catch (CancellationException e) { postResultIfNotInvoked(null); }
            }
        };
    }

    private void postResultIfNotInvoked(Result r) { if (!mTaskInvoked.get()) postResult(r); }
    private void postResult(final Result r) { sMain.post(new Runnable() { public void run() { finish(r); } }); }
    private void finish(Result r) {
        if (isCancelled()) onCancelled(r); else onPostExecute(r);
        mStatus = Status.FINISHED;
    }

    public final Status getStatus() { return mStatus; }
    protected abstract Result doInBackground(Params... params);
    protected void onPreExecute() {}
    protected void onPostExecute(Result result) {}
    protected void onProgressUpdate(Progress... values) {}
    protected void onCancelled(Result result) { onCancelled(); }
    protected void onCancelled() {}
    public final boolean isCancelled() { return mCancelled.get(); }
    public final boolean cancel(boolean mayInterrupt) { mCancelled.set(true); return mFuture.cancel(mayInterrupt); }
    public final Result get() throws InterruptedException, ExecutionException { return mFuture.get(); }
    public final Result get(long t, TimeUnit u) throws InterruptedException, ExecutionException, TimeoutException { return mFuture.get(t, u); }

    @SafeVarargs public final AsyncTask<Params, Progress, Result> execute(Params... params) { return executeOnExecutor(sDefaultExecutor, params); }
    @SafeVarargs public final AsyncTask<Params, Progress, Result> executeOnExecutor(Executor exec, Params... params) {
        if (mStatus != Status.PENDING) {
            throw new IllegalStateException(mStatus == Status.RUNNING ? "Cannot execute task: the task is already running."
                : "Cannot execute task: the task has already been executed (a task can be executed only once)");
        }
        mStatus = Status.RUNNING;
        onPreExecute();
        mParams = params;
        exec.execute(mFuture);
        return this;
    }
    public static void execute(Runnable r) { sDefaultExecutor.execute(r); }
    @SafeVarargs protected final void publishProgress(final Progress... values) {
        if (!isCancelled()) sMain.post(new Runnable() { public void run() { onProgressUpdate(values); } });
    }
}
