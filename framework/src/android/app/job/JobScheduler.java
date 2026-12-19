package android.app.job;
import java.util.ArrayList;
import java.util.List;
/** 予定を覚えるだけ（DexVM ではバックグラウンドの仕事は動かさない） */
public abstract class JobScheduler {
    public static final int RESULT_FAILURE = 0, RESULT_SUCCESS = 1;
    public abstract int schedule(JobInfo j);
    public abstract int enqueue(JobInfo j, JobWorkItem w);
    public abstract void cancel(int id);
    public abstract void cancelAll();
    public abstract List<JobInfo> getAllPendingJobs();
    public abstract JobInfo getPendingJob(int id);
    public static class Impl extends JobScheduler {
        private final ArrayList<JobInfo> jobs = new ArrayList<>();
        public Impl() {}
        public int schedule(JobInfo j) { cancel(j.getId()); jobs.add(j); return RESULT_SUCCESS; }
        public int enqueue(JobInfo j, JobWorkItem w) { return schedule(j); }
        public void cancel(int id) { for (int i = jobs.size() - 1; i >= 0; i--) if (jobs.get(i).getId() == id) jobs.remove(i); }
        public void cancelAll() { jobs.clear(); }
        public List<JobInfo> getAllPendingJobs() { return new ArrayList<>(jobs); }
        public JobInfo getPendingJob(int id) { for (JobInfo j : jobs) if (j.getId() == id) return j; return null; }
    }
}
