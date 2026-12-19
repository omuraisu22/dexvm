package android.app;

/** アプリ全体。DexVM では ActivityLifecycleCallbacks の型だけ使う */
public class Application extends android.content.ContextWrapper {
    public Application() { super(null); }
    public void onCreate() {}
    public void onTerminate() {}
    public void onLowMemory() {}
    public void onTrimMemory(int level) {}
    public void onConfigurationChanged(android.content.res.Configuration c) {}
    /** 全部の Activity の一生を知らせる（Swift の lifecycle が呼ぶ） */
    public native void registerActivityLifecycleCallbacks(ActivityLifecycleCallbacks cb);
    public native void unregisterActivityLifecycleCallbacks(ActivityLifecycleCallbacks cb);
    public void registerComponentCallbacks(android.content.ComponentCallbacks cb) {}
    public void unregisterComponentCallbacks(android.content.ComponentCallbacks cb) {}
    public static String getProcessName() { return dexvm.Host.packageName(); }
    public interface ActivityLifecycleCallbacks {
        default void onActivityPreCreated(Activity a, android.os.Bundle b) {}
        void onActivityCreated(Activity a, android.os.Bundle b);
        default void onActivityPostCreated(Activity a, android.os.Bundle b) {}
        default void onActivityPreStarted(Activity a) {}
        void onActivityStarted(Activity a);
        default void onActivityPostStarted(Activity a) {}
        default void onActivityPreResumed(Activity a) {}
        void onActivityResumed(Activity a);
        default void onActivityPostResumed(Activity a) {}
        default void onActivityPrePaused(Activity a) {}
        void onActivityPaused(Activity a);
        default void onActivityPostPaused(Activity a) {}
        default void onActivityPreStopped(Activity a) {}
        void onActivityStopped(Activity a);
        default void onActivityPostStopped(Activity a) {}
        default void onActivityPreSaveInstanceState(Activity a, android.os.Bundle b) {}
        void onActivitySaveInstanceState(Activity a, android.os.Bundle b);
        default void onActivityPostSaveInstanceState(Activity a, android.os.Bundle b) {}
        default void onActivityPreDestroyed(Activity a) {}
        void onActivityDestroyed(Activity a);
        default void onActivityPostDestroyed(Activity a) {}
    }
}
