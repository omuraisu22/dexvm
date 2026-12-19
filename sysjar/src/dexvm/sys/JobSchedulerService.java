package dexvm.sys;

import android.app.job.IJobScheduler;
import android.app.job.JobInfo;
import android.app.job.JobScheduler;
import android.app.job.JobWorkItem;
import android.content.pm.ParceledListSlice;
import java.util.ArrayList;
import java.util.LinkedHashMap;

/**
 * 本物の JobSchedulerService（"jobscheduler"）の代わり。頼まれた仕事（JobInfo）を覚える。
 * まだ動かさない（本物は条件がそろうとアプリの JobService につないで動かす）。
 */
public abstract class JobSchedulerService extends JobSchedulerServiceDefaults {
    private final LinkedHashMap<String, JobInfo> jobs = new LinkedHashMap<>();
    private static String key(String ns, int id) { return (ns == null ? "" : ns) + ":" + id; }

    @Override public int schedule(String namespace, JobInfo job) {
        jobs.put(key(namespace, job.getId()), job);
        return JobScheduler.RESULT_SUCCESS;
    }
    @Override public int enqueue(String namespace, JobInfo job, JobWorkItem work) { return schedule(namespace, job); }
    @Override public int scheduleAsPackage(String namespace, JobInfo job, String pkg, int userId, String tag) { return schedule(namespace, job); }
    @Override public void cancel(String namespace, int id) { jobs.remove(key(namespace, id)); }
    @Override public void cancelAll() { jobs.clear(); }
    @Override public void cancelAllInNamespace(String namespace) {
        String p = (namespace == null ? "" : namespace) + ":";
        jobs.keySet().removeIf(k -> k.startsWith(p));
    }
    @Override public ParceledListSlice<JobInfo> getAllPendingJobsInNamespace(String namespace) {
        ArrayList<JobInfo> l = new ArrayList<>();
        String p = (namespace == null ? "" : namespace) + ":";
        for (java.util.Map.Entry<String, JobInfo> e : jobs.entrySet()) if (e.getKey().startsWith(p)) l.add(e.getValue());
        return new ParceledListSlice<>(l);
    }
    @Override public java.util.Map<String, ParceledListSlice<JobInfo>> getAllPendingJobs() {
        java.util.HashMap<String, ParceledListSlice<JobInfo>> m = new java.util.HashMap<>();
        java.util.HashMap<String, ArrayList<JobInfo>> by = new java.util.HashMap<>();
        for (java.util.Map.Entry<String, JobInfo> e : jobs.entrySet()) {
            String ns = e.getKey().substring(0, e.getKey().lastIndexOf(':'));
            by.computeIfAbsent(ns.isEmpty() ? null : ns, k -> new ArrayList<>()).add(e.getValue());
        }
        for (java.util.Map.Entry<String, ArrayList<JobInfo>> e : by.entrySet()) m.put(e.getKey(), new ParceledListSlice<>(e.getValue()));
        return m;
    }
    @Override public JobInfo getPendingJob(String namespace, int id) { return jobs.get(key(namespace, id)); }
    @Override public java.util.List<JobInfo> getStartedJobs() { return new ArrayList<>(); }
    @Override public boolean canRunUserInitiatedJobs(String pkg) { return true; }

    // --- step53: 予約された仕事がなぜ待っているか。動いている時は EXECUTING、予約が無ければ INVALID_JOB_ID、他は理由不明
    @Override public int getPendingJobReason(String namespace, int id) {
        if (jobs.get(key(namespace, id)) == null) return android.app.job.JobScheduler.PENDING_JOB_REASON_INVALID_JOB_ID;
        return android.app.job.JobScheduler.PENDING_JOB_REASON_UNDEFINED;
    }
    // --- step56k: 待っている理由（getPendingJobReason と同じ答えを配列で）。履歴と集計は取っていない
    private static void checkNs56k(String ns) {
        if (ns != null && ns.isEmpty()) throw new IllegalArgumentException("namespace cannot be empty");
        if (ns != null && ns.length() > 1000) throw new IllegalArgumentException("namespace cannot be more than 1000 characters");
    }
    @Override public int[] getPendingJobReasons(String namespace, int id) { checkNs56k(namespace); return new int[] { getPendingJobReason(namespace, id) }; }
    @Override public java.util.List<android.app.job.PendingJobReasonsInfo> getPendingJobReasonsHistory(String namespace, int id) { checkNs56k(namespace); return new java.util.ArrayList<>(); }
    @Override public java.util.Map<String, android.os.ParcelDuration> getPendingJobReasonStats(String namespace, int id) { checkNs56k(namespace); return new java.util.HashMap<>(); }
    // 利用者が始めた仕事の許可（RUN_USER_INITIATED_JOBS は普通の許可）。本物は自分のパッケージだけ聞ける
    @Override public boolean hasRunUserInitiatedJobsPermission(String pkg, int userId) {
        if (pkg == null || !pkg.equals(Sys.app("package"))) throw new SecurityException("Caller uid " + android.os.Binder.getCallingUid() + " cannot query RUN_USER_INITIATED_JOBS permission for package " + pkg);
        return DefHit.holds("android.permission.RUN_USER_INITIATED_JOBS");
    }
}
