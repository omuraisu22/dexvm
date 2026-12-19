package dexvm.sys;

import android.view.ISensitiveContentProtectionManager;

/** 本物の SensitiveContentProtectionManagerService の代わり（画面共有の時に隠す係。画面共有は無いので何もしない） */
public abstract class SensitiveContentProtectionService extends ISensitiveContentProtectionManager.Stub {
    @Override public void setSensitiveContentProtection(android.os.IBinder windowToken, String packageName, boolean isShowingSensitiveContent) { }
}
