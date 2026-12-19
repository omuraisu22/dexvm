package com.example.pooltest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.util.concurrent.*;
public class MainActivity extends Activity {
    static int live() { return Thread.activeCount(); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        new Thread(() -> {
            try {
                ExecutorService cached = Executors.newCachedThreadPool();
                ThreadPoolExecutor ok = new ThreadPoolExecutor(0, Integer.MAX_VALUE, 60, TimeUnit.SECONDS, new SynchronousQueue<Runnable>());
                Log.i("PT", "keepAlive " + ok.getKeepAliveTime(TimeUnit.MILLISECONDS) + " ms");
                final CountDownLatch l = new CountDownLatch(16);
                for (int i = 0; i < 8; i++) {
                    cached.execute(() -> { try { Thread.sleep(300); } catch (InterruptedException e) {} l.countDown(); });
                    ok.execute(() -> { try { Thread.sleep(300); } catch (InterruptedException e) {} l.countDown(); });
                }
                l.await();
                Log.i("PT", "busy pool " + ((ThreadPoolExecutor) cached).getPoolSize() + " + " + ok.getPoolSize() + " live " + live());
                Thread.sleep(6000);
                Log.i("PT", "idle pool " + ((ThreadPoolExecutor) cached).getPoolSize() + " + " + ok.getPoolSize() + " live " + live());
                Log.i("PT", "rx " + System.getProperty("rx3.io-keep-alive-time") + " getLong " + Long.getLong("rx3.io-keep-alive-time", 60) + " none " + Long.getLong("no.such", 7) + " int " + Integer.getInteger("rx3.io-keep-alive-time", 9));
                // 使い回し: もう一度仕事を入れても動く
                final CountDownLatch l2 = new CountDownLatch(4);
                for (int i = 0; i < 4; i++) ok.execute(l2::countDown);
                l2.await();
                Log.i("PT", "again ok");
                // RxJava の io の作り: 1 本の ScheduledThreadPoolExecutor を、暇になったら shutdownNow で止める
                int before = live();
                ScheduledThreadPoolExecutor st = new ScheduledThreadPoolExecutor(1);
                st.submit(() -> {}).get();
                Log.i("PT", "sched live " + live() + " (before " + before + ")");
                st.shutdownNow();
                st.awaitTermination(2, TimeUnit.SECONDS);
                Thread.sleep(500);
                Log.i("PT", "sched after shutdownNow live " + live() + " terminated " + st.isTerminated());
                Thread p = new Thread(() -> { java.util.concurrent.locks.LockSupport.park(); Log.i("PT", "park woke " + Thread.currentThread().isInterrupted()); });
                p.start(); Thread.sleep(300); p.interrupt(); p.join(2000);
                Log.i("PT", "park thread alive " + p.isAlive());
                // RxJava の「掃除係」と同じ: scheduleWithFixedDelay が決まった間隔で動くか
                final java.util.concurrent.atomic.AtomicInteger ticks = new java.util.concurrent.atomic.AtomicInteger();
                ScheduledThreadPoolExecutor ev = new ScheduledThreadPoolExecutor(1);
                ev.scheduleWithFixedDelay(ticks::incrementAndGet, 500_000_000L, 500_000_000L, TimeUnit.NANOSECONDS);
                Thread.sleep(3200);
                Log.i("PT", "fixed delay ticks " + ticks.get() + " (6 前後なら正しい)");
                ev.shutdownNow();
                // 決まった数のプール（Room の arch_disk_io と同じ）: 暇になったらスレッドが減るか・また動くか
                ExecutorService fixed = Executors.newFixedThreadPool(4);
                final CountDownLatch l3 = new CountDownLatch(4);
                for (int i = 0; i < 4; i++) fixed.execute(() -> { try { Thread.sleep(200); } catch (InterruptedException e) {} l3.countDown(); });
                l3.await();
                Log.i("PT", "fixed busy " + ((ThreadPoolExecutor) fixed).getPoolSize());
                Thread.sleep(7000);
                Log.i("PT", "fixed idle " + ((ThreadPoolExecutor) fixed).getPoolSize() + " core " + ((ThreadPoolExecutor) fixed).getCorePoolSize());
                Future<String> ff = fixed.submit(() -> "x");
                Log.i("PT", "fixed again " + ff.get(3, TimeUnit.SECONDS));
                fixed.shutdown();
                // 暇な時間より長い予定の仕事が、ちゃんと動くか
                ScheduledThreadPoolExecutor late = new ScheduledThreadPoolExecutor(1);
                ScheduledFuture<String> lf = late.schedule(() -> "late", 6500, TimeUnit.MILLISECONDS);
                Log.i("PT", "late " + lf.get(10, TimeUnit.SECONDS));
                late.shutdown();
            } catch (Throwable e) { Log.i("PT", "error " + e); }
            Log.i("PT", "done");
        }).start();
    }
}
