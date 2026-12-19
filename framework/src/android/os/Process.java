package android.os;

/** DexVM: プロセスは 1 つだけ */
public class Process {
    public static final int THREAD_PRIORITY_DEFAULT = 0;
    public static final int THREAD_PRIORITY_LOWEST = 19;
    public static final int THREAD_PRIORITY_BACKGROUND = 10;
    public static final int THREAD_PRIORITY_FOREGROUND = -2;
    public static final int THREAD_PRIORITY_DISPLAY = -4;
    public static final int THREAD_PRIORITY_URGENT_DISPLAY = -8;
    public static final int THREAD_PRIORITY_AUDIO = -16;
    public static final int THREAD_PRIORITY_URGENT_AUDIO = -19;
    public static final int THREAD_PRIORITY_MORE_FAVORABLE = -1;
    public static final int THREAD_PRIORITY_LESS_FAVORABLE = 1;
    public static final int SYSTEM_UID = 1000;
    public static final int FIRST_APPLICATION_UID = 10000;
    public static final int LAST_APPLICATION_UID = 19999;
    public static final int SIGNAL_KILL = 9;
    public static final int SIGNAL_QUIT = 3;

    public static int myPid() { return 4242; }
    public static int myTid() { return 4242; }
    public static int myUid() { return 10100; }
    public static UserHandle myUserHandle() { return UserHandle.of(0); }
    public static boolean isApplicationUid(int uid) { return uid >= FIRST_APPLICATION_UID; }
    public static boolean isIsolated() { return false; }
    public static boolean is64Bit() { return true; }
    public static long getElapsedCpuTime() { return SystemClock.elapsedRealtime(); }
    public static long getStartElapsedRealtime() { return 0; }
    public static long getStartUptimeMillis() { return 0; }
    public static String myProcessName() { return dexvm.Host.packageName(); }
    public static void setThreadPriority(int tid, int priority) {}
    public static void setThreadPriority(int priority) {}
    public static int getThreadPriority(int tid) { return 0; }
    public static int getUidForName(String name) { return -1; }
    public static int getGidForName(String name) { return -1; }
    public static void killProcess(int pid) { throw new RuntimeException("killProcess"); }
    public static void sendSignal(int pid, int signal) {}
}
