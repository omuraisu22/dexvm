package dexvm;

/** スレッドに係が無いときの「受け止められなかった例外」の係（本物では ThreadGroup）。
 *  本物の Android はここでアプリを終わらせる（FATAL EXCEPTION）が、DexVM はログに出して続ける */
public final class GroupHandler implements Thread.UncaughtExceptionHandler {
    public static final GroupHandler INSTANCE = new GroupHandler();
    private GroupHandler() {}
    @Override public void uncaughtException(Thread t, Throwable e) {
        android.util.Log.e("AndroidRuntime", "FATAL EXCEPTION: " + t.getName() + "（DexVM はアプリを終わらせずに続けます）", e);
    }
}
