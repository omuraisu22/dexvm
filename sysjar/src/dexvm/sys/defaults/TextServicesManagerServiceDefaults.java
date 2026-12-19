package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（TextServicesManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class TextServicesManagerServiceDefaults extends com.android.internal.textservice.ITextServicesManager.Stub {
    protected TextServicesManagerServiceDefaults() { super(); }
    @Override public void finishSpellCheckerService(int p0, com.android.internal.textservice.ISpellCheckerSessionListener p1) { /* 本物と同じ答え */ }
    @Override public void getSpellCheckerService(int p0, java.lang.String p1, java.lang.String p2, com.android.internal.textservice.ITextServicesSessionListener p3, com.android.internal.textservice.ISpellCheckerSessionListener p4, android.os.Bundle p5, int p6) { /* 本物と同じ答え */ }
}
