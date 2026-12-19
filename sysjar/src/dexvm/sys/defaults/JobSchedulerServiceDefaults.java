package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（JobSchedulerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class JobSchedulerServiceDefaults extends android.app.job.IJobScheduler.Stub {
    protected JobSchedulerServiceDefaults() { super(); }
    protected JobSchedulerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public android.content.pm.ParceledListSlice getAllJobSnapshots() { throw DefHit.denyMsg("JobSchedulerService.getAllJobSnapshots", "getAllJobSnapshots() is system internal use only."); }
    @Override public void notePendingUserRequestedAppStop(java.lang.String p0, int p1, java.lang.String p2) { throw DefHit.deny("JobSchedulerService.notePendingUserRequestedAppStop", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public void registerUserVisibleJobObserver(android.app.job.IUserVisibleJobObserver p0) { throw DefHit.deny("JobSchedulerService.registerUserVisibleJobObserver", "android.permission.MANAGE_ACTIVITY_TASKS"); }
    @Override public void unregisterUserVisibleJobObserver(android.app.job.IUserVisibleJobObserver p0) { throw DefHit.deny("JobSchedulerService.unregisterUserVisibleJobObserver", "android.permission.MANAGE_ACTIVITY_TASKS"); }
}
