package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ContentService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ContentServiceDefaults extends android.content.IContentService.Stub {
    protected ContentServiceDefaults() { super(); }
    protected ContentServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void onDbCorruption(java.lang.String p0, java.lang.String p1, java.lang.String p2) { /* 本物と同じ答え */ }
    @Override public void putCache(java.lang.String p0, android.net.Uri p1, android.os.Bundle p2, int p3) { throw DefHit.deny("ContentService.putCache", "android.permission.CACHE_CONTENT"); }
    @Override public void resetTodayStats() { throw DefHit.deny("ContentService.resetTodayStats", "@system"); }
}
