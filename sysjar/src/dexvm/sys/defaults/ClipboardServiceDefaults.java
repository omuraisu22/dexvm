package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ClipboardService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ClipboardServiceDefaults extends android.content.IClipboard.Stub {
    protected ClipboardServiceDefaults() { super(); }
    protected ClipboardServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void setClipboardAccessNotificationsEnabledForUser(boolean p0, int p1) { throw DefHit.deny("ClipboardService.setClipboardAccessNotificationsEnabledForUser", "android.permission.MANAGE_CLIPBOARD_ACCESS_NOTIFICATION"); }
}
