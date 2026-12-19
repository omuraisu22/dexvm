package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（AppTask）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class AppTaskDefaults extends android.app.IAppTask.Stub {
    protected AppTaskDefaults() { super(); }
    @Override public void moveTaskTo(int p0, android.graphics.Rect p1, android.os.IRemoteCallback p2, java.lang.String p3) { throw DefHit.deny("AppTask.moveTaskTo", "android.permission.REPOSITION_SELF_WINDOWS"); }
    @Override public void requestWindowingLayer(int p0, android.os.IRemoteCallback p1) { DefHit.need("AppTask.requestWindowingLayer", "android.permission.USE_PINNED_WINDOWING_LAYER");}
}
