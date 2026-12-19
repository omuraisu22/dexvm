package dexvm.sys;

import android.accessibilityservice.AccessibilityServiceInfo;
import android.content.pm.ParceledListSlice;
import android.os.IBinder;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.IAccessibilityManager;
import android.view.accessibility.IAccessibilityManagerClient;
import java.util.ArrayList;
import java.util.List;

/** 本物の AccessibilityManagerService の代わり。ユーザー補助のサービスは無く、全部「切」 */
public abstract class AccessibilityManagerService extends AccessibilityManagerServiceDefaults {
    /** 本物は IntPair（上 32 ビット = 状態のフラグ、下 = 推奨の時間）。全部 0 */
    @Override public long addClient(IAccessibilityManagerClient c, int userId) { return 0L; }
    @Override public List<AccessibilityServiceInfo> getEnabledAccessibilityServiceList(int feedbackType, int userId) { return new ArrayList<>(); }
    @Override public ParceledListSlice<AccessibilityServiceInfo> getInstalledAccessibilityServiceList(int userId) { return new ParceledListSlice<>(new ArrayList<AccessibilityServiceInfo>()); }
    @Override public List<String> getAccessibilityShortcutTargets(int type, int userId) { return new ArrayList<>(); }
    @Override public long getRecommendedTimeoutMillis() { return 0L; }
    @Override public int getFocusStrokeWidth() { return 4; }
    @Override public int getFocusColor() { return 0xFF52A0FF; }
    @Override public IBinder getWindowToken(int windowId, int userId) { return null; }
    @Override public void interrupt(int userId) { }
    @Override public void sendAccessibilityEvent(AccessibilityEvent e, int userId) { }
    @Override public boolean isSystemAudioCaptioningUiEnabled(int userId) { return false; }
    // --- step56k: 画面ごとの「ユーザー補助とのつなぎ」。本物は番号を 1 つずつ配る（サービスが無くても受け付ける）
    private static int nextWindowId56k = 1;
    @Override public synchronized int addAccessibilityInteractionConnection(android.view.IWindow w, android.os.IBinder leash, android.view.accessibility.IAccessibilityInteractionConnection c, String pkg, int userId) {
        return nextWindowId56k++;
    }
}
