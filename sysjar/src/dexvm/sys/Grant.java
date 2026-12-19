package dexvm.sys;

import android.content.AttributionSource;
import android.content.pm.PackageManager;
import android.os.PermissionEnforcer;

/** 係の権限の確かめ（AIDL の @EnforcePermission）。step56k から本物と同じく、呼んだアプリが持っている許可だけ許す（Unheld と同じ判定） */
final class Grant extends PermissionEnforcer {
    static final Grant ALL = new Grant();
    private Grant() { super(); }
    @Override protected int checkPermission(String permission, AttributionSource source) { return Unheld.check(permission, source == null ? android.os.Binder.getCallingUid() : source.getUid()); }
    @Override protected int checkPermission(String permission, int pid, int uid) { return Unheld.check(permission, uid); }
}
