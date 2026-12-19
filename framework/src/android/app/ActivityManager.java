package android.app;

import android.content.ComponentName;
import java.util.ArrayList;
import java.util.List;

/** DexVM: プロセスは 1 つ、メモリはたっぷりあることにする */
public class ActivityManager {
    public static class RunningAppProcessInfo {
        public int pid = android.os.Process.myPid();
        public String processName = dexvm.Host.packageName();
        public int importance = 100;
        public int uid = android.os.Process.myUid();
        public String[] pkgList = { dexvm.Host.packageName() };
    }
    public static class RunningServiceInfo {
        public int pid;
        public ComponentName service;
    }
    public static class RecentTaskInfo {
        public int numActivities = 1;
    }
    public static class AppTask {
        public RecentTaskInfo getTaskInfo() { return new RecentTaskInfo(); }
        public void finishAndRemoveTask() {}
    }
    public static class MemoryInfo {
        public long availMem = 1L << 30, totalMem = 3L << 30, threshold = 64L << 20;
        public boolean lowMemory;
    }

    public int getMemoryClass() { return 256; }
    public int getLargeMemoryClass() { return 512; }
    public boolean isLowRamDevice() { return false; }
    public static boolean isRunningInTestHarness() { return false; }
    public static boolean isUserAMonkey() { return false; }
    public void getMemoryInfo(MemoryInfo out) {}
    public List<RunningAppProcessInfo> getRunningAppProcesses() {
        List<RunningAppProcessInfo> l = new ArrayList<>(); l.add(new RunningAppProcessInfo()); return l;
    }
    public List<RunningServiceInfo> getRunningServices(int max) { return new ArrayList<>(); }
    public List<AppTask> getAppTasks() { List<AppTask> l = new ArrayList<>(); l.add(new AppTask()); return l; }
    public List<Object> getHistoricalProcessExitReasons(String pkg, int pid, int max) { return new ArrayList<>(); }
    public static void getMyMemoryState(RunningAppProcessInfo out) {}
}
