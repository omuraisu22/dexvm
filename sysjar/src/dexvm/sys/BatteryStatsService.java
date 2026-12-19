package dexvm.sys;

import com.android.internal.app.IBatteryStats;

/** 本物の BatteryStatsService（"batterystats"）の代わり。電池の使い方の記録はしない（呼ばれても何もしない） */
public abstract class BatteryStatsService extends BatteryStatsServiceDefaults {
    @Override public boolean isCharging() { return true; }

    // --- step53: 電池はいつも満タン（BatteryService と同じ）なので、満充電までの残り時間は 0
    @Override public long computeChargeTimeRemaining() { return 0; }
    // 電池が切れるまでの時間は分からない（本物でも、つないでいる間は -1）
    @Override public long computeBatteryTimeRemaining() { return -1; }

    // --- step56j: SystemHealthManager.takeMyUidSnapshot など。DexVM は電池の使い方を量っていないので、自分のアプリの分は
    // 「量った値が 1 つも無い」HealthStats を返す（嘘の数字は入れない）。ほかのアプリの分は、本物と同じく BATTERY_STATS が要るので断る
    private static android.os.health.HealthStatsParceler empty() {
        DefHit.once("BatteryStatsService.snapshot", "電池の使い方を聞かれた: DexVM は量っていないので、値の無い答えを返した");
        return new android.os.health.HealthStatsParceler(new android.os.health.HealthStatsWriter(android.os.health.UidHealthStats.CONSTANTS));
    }
    private static String notMine(int[] uids) {
        int me = android.os.Binder.getCallingUid();
        for (int u : uids) if (u != me) return "takeUidSnapshots: Neither user " + me + " nor current process has android.permission.BATTERY_STATS.";
        return null;
    }
    @Override public android.os.health.HealthStatsParceler takeUidSnapshot(int uid) {
        String e = notMine(new int[] { uid });
        if (e != null) throw DefHit.deny("BatteryStatsService.takeUidSnapshot", "android.permission.BATTERY_STATS");
        return empty();
    }
    @Override public android.os.health.HealthStatsParceler[] takeUidSnapshots(int[] uids) {
        if (notMine(uids) != null) throw DefHit.deny("BatteryStatsService.takeUidSnapshots", "android.permission.BATTERY_STATS");
        android.os.health.HealthStatsParceler[] r = new android.os.health.HealthStatsParceler[uids.length];
        for (int i = 0; i < r.length; i++) r[i] = empty();
        return r;
    }
    /** 答えは ResultReceiver へ（0 = 成功・"uid_snapshots"、2 = SecurityException・"exception"）。SystemHealthManager がこの形で読む */
    @Override public void takeUidSnapshotsAsync(int[] uids, android.os.ResultReceiver rr) {
        if (rr == null) return;
        android.os.Bundle b = new android.os.Bundle();
        String e = uids == null ? "uids is null" : notMine(uids);
        if (e != null) {
            DefHit.deny("BatteryStatsService.takeUidSnapshotsAsync", "android.permission.BATTERY_STATS");
            b.putString("exception", e);
            rr.send(uids == null ? 1 : 2, b);
            return;
        }
        android.os.health.HealthStatsParceler[] r = new android.os.health.HealthStatsParceler[uids.length];
        for (int i = 0; i < r.length; i++) r[i] = empty();
        b.putParcelableArray("uid_snapshots", r);
        rr.send(0, b);
    }
}
