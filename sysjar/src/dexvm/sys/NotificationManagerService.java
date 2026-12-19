package dexvm.sys;

import android.app.INotificationManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationChannelGroup;
import android.content.pm.ParceledListSlice;
import android.service.notification.StatusBarNotification;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import android.os.Binder;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.app.ITransientNotification;
import android.app.ITransientNotificationCallback;

/**
 * 本物の NotificationManagerService（"notification"）の代わり。チャンネルと出ている通知を覚える。
 * 通知の見た目（ステータスバー）はまだ無いので、出した通知はログに書く。
 */
public abstract class NotificationManagerService extends NotificationManagerServiceDefaults {
    private final LinkedHashMap<String, NotificationChannel> channels = new LinkedHashMap<>();
    private final LinkedHashMap<String, NotificationChannelGroup> groups = new LinkedHashMap<>();
    private final LinkedHashMap<String, Notification> active = new LinkedHashMap<>();

    @Override public void createNotificationChannels(String pkg, ParceledListSlice list) {
        for (Object o : list.getList()) { NotificationChannel c = (NotificationChannel) o; channels.put(c.getId(), c); }
    }
    @Override public void createNotificationChannelsForPackage(String pkg, int uid, ParceledListSlice list) { createNotificationChannels(pkg, list); }
    @Override public void createNotificationChannelGroups(String pkg, ParceledListSlice list) {
        for (Object o : list.getList()) { NotificationChannelGroup g = (NotificationChannelGroup) o; groups.put(g.getId(), g); }
    }
    @Override public NotificationChannel getNotificationChannel(String callingPkg, int userId, String pkg, String channelId) { return channels.get(channelId); }
    @Override public ParceledListSlice getNotificationChannels(String callingPkg, String pkg, int userId) { return new ParceledListSlice(new ArrayList<>(channels.values())); }
    @Override public ParceledListSlice getNotificationChannelGroups(String pkg) { return new ParceledListSlice(new ArrayList<>(groups.values())); }
    @Override public void deleteNotificationChannel(String pkg, String channelId) { channels.remove(channelId); }
    @Override public void deleteNotificationChannelGroup(String pkg, String groupId) { groups.remove(groupId); }
    @Override public synchronized void enqueueNotificationWithTag(String pkg, String opPkg, String tag, int id, Notification n, int userId) {
        active.put(tag + ":" + id, n);
        CharSequence title = n.extras == null ? null : n.extras.getCharSequence(Notification.EXTRA_TITLE);
        Sys.log("通知: " + (title != null ? title : "(題なし)") + "（" + n.getChannelId() + "）");
    }
    @Override public synchronized void cancelNotificationWithTag(String pkg, String opPkg, String tag, int id, int userId) { active.remove(tag + ":" + id); }
    @Override public StatusBarNotification[] getActiveNotifications(String callingPkg) { return sbns(); }
    private synchronized StatusBarNotification[] sbns() {
        ArrayList<StatusBarNotification> l = new ArrayList<>();
        String pkg = Sys.app("package");
        for (java.util.Map.Entry<String, Notification> e : active.entrySet()) {
            String k = e.getKey(); int c = k.lastIndexOf(':');
            String tag = k.substring(0, c); int id = Integer.parseInt(k.substring(c + 1));
            l.add(new StatusBarNotification(pkg, pkg, id, "null".equals(tag) ? null : tag, android.os.Process.myUid(), android.os.Process.myPid(),
                    e.getValue(), android.os.Process.myUserHandle(), null, e.getValue().when));
        }
        return l.toArray(new StatusBarNotification[0]);
    }
    @Override public boolean areNotificationsEnabledForPackage(String pkg, int uid) { return true; }

    // トースト（画面の下に少しだけ出る知らせ）。字だけのトーストは本物ではシステムが描くので、ページが描く（ログの「トースト: 」の行）
    private Handler main;
    private Handler main() { if (main == null) main = new Handler(Looper.getMainLooper()); return main; }
    private static long ms(int duration) { return duration == 1 ? 3500 : 2000; }
    @Override public boolean enqueueTextToast(String pkg, IBinder token, CharSequence text, int duration, boolean isUiContext, int displayId, final ITransientNotificationCallback cb) {
        Sys.log((duration == 1 ? "トースト（長め）: " : "トースト: ") + String.valueOf(text).replace('\n', ' '));
        if (cb != null) {
            try { cb.onToastShown(); } catch (Exception e) {}
            main().postDelayed(() -> { try { cb.onToastHidden(); } catch (Exception e) {} }, ms(duration));
        }
        return true;
    }
    // 自分で描くトースト（setView を使った古い形）: アプリに窓を出させ、時間が来たら消させる
    @Override public boolean enqueueToast(String pkg, IBinder token, final ITransientNotification cb, int duration, boolean isUiContext, int displayId) {
        if (cb == null) return false;
        Sys.log("トースト（アプリが描く形）を出します");
        try { cb.show(new Binder()); } catch (Exception e) { Sys.log("トーストを出せませんでした: " + e); return true; }
        main().postDelayed(() -> { try { cb.hide(); } catch (Exception e) {} }, ms(duration));
        return true;
    }
    @Override public void cancelToast(String pkg, IBinder token) {}
    @Override public void finishToken(String pkg, IBinder token) {}
    @Override public void setToastRateLimitingEnabled(boolean enable) {}

    // --- step50 ---
    @Override public StatusBarNotification[] getActiveNotificationsWithAttribution(String callingPkg, String callingAttributionTag) { return sbns(); }
    @Override public ParceledListSlice getAppActiveNotifications(String callingPkg, int userId) { return new ParceledListSlice(java.util.Arrays.asList(sbns())); }
    @Override public int getPackageImportance(String pkg) { return android.app.NotificationManager.IMPORTANCE_DEFAULT; }
    @Override public boolean canShowBadge(String pkg, int uid) { return true; }
    @Override public boolean areBubblesAllowed(String pkg) { return false; }
    @Override public boolean areBubblesEnabled(android.os.UserHandle user) { return false; }
    @Override public int getBubblePreferenceForPackage(String pkg, int uid) { return 0; }
    @Override public boolean getPrivateNotificationsAllowed() { return true; }
    @Override public boolean isImportanceLocked(String pkg, int uid) { return false; }
    @Override public boolean canUseFullScreenIntent(android.content.AttributionSource attributionSource) { return true; }
    @Override public boolean canNotifyAsPackage(String callingPkg, String targetPkg, int userId) { return callingPkg != null && callingPkg.equals(targetPkg); }
    @Override public NotificationChannel getNotificationChannelForPackage(String pkg, int uid, String channelId, String conversationId, boolean includeDeleted) { return channels.get(channelId); }
    @Override public ParceledListSlice getNotificationChannelsForPackage(String pkg, int uid, boolean includeDeleted) { return new ParceledListSlice(new ArrayList<>(channels.values())); }
    @Override public int getNumNotificationChannelsForPackage(String pkg, int uid, boolean includeDeleted) { return channels.size(); }
    @Override public NotificationChannelGroup getNotificationChannelGroup(String pkg, String channelGroupId) { return groups.get(channelGroupId); }
    @Override public NotificationChannelGroup getNotificationChannelGroupForPackage(String groupId, String pkg, int uid) { return groups.get(groupId); }
    @Override public ParceledListSlice getNotificationChannelGroupsForPackage(String pkg, int uid, boolean includeDeleted) { return new ParceledListSlice(new ArrayList<>(groups.values())); }
    @Override public ParceledListSlice getNotificationChannelGroupsWithoutChannels(String pkg) { return new ParceledListSlice(new ArrayList<>(groups.values())); }
    @Override public NotificationChannel getConversationNotificationChannel(String callingPkg, int userId, String pkg, String channelId, boolean returnParentIfNoConversationChannel, String conversationId) { return channels.get(channelId); }

    // --- step53: 全部消す・おやすみモードの決まり・代わりに出すアプリなどを覚える ---
    @Override public synchronized void cancelAllNotifications(String pkg, int userId) { active.clear(); }
    private final LinkedHashMap<String, android.app.AutomaticZenRule> zenRules = new LinkedHashMap<>();
    private int zenRuleNo = 1, filter = android.app.NotificationManager.INTERRUPTION_FILTER_ALL, zenMode = 0;
    private String delegate;
    private android.app.NotificationManager.Policy policy = new android.app.NotificationManager.Policy(0, 0, 0);
    @Override public synchronized String addAutomaticZenRule(android.app.AutomaticZenRule r, String pkg, boolean fromUser) {
        if (r == null) throw new IllegalArgumentException("AutomaticZenRule が null です");
        String id = "dexvm-zen-" + (zenRuleNo++);
        zenRules.put(id, r);
        return id;
    }
    @Override public synchronized android.app.AutomaticZenRule getAutomaticZenRule(String id) { return zenRules.get(id); }
    @Override public synchronized ParceledListSlice getAutomaticZenRules() {
        ArrayList<android.app.AutomaticZenRule.AzrWithId> l = new ArrayList<>();
        for (java.util.Map.Entry<String, android.app.AutomaticZenRule> e : zenRules.entrySet()) l.add(new android.app.AutomaticZenRule.AzrWithId(e.getKey(), e.getValue()));
        return new ParceledListSlice(l);
    }
    @Override public synchronized boolean updateAutomaticZenRule(String id, android.app.AutomaticZenRule r, boolean fromUser) {
        if (!zenRules.containsKey(id)) throw new SecurityException("その決まりはありません: " + id);
        zenRules.put(id, r); return true;
    }
    @Override public synchronized boolean removeAutomaticZenRule(String id, boolean fromUser) { return zenRules.remove(id) != null; }
    @Override public synchronized boolean removeAutomaticZenRules(String pkg, boolean fromUser) { boolean had = !zenRules.isEmpty(); zenRules.clear(); return had; }
    private final java.util.HashMap<String, Integer> zenState = new java.util.HashMap<>();
    @Override public synchronized void setAutomaticZenRuleState(String id, android.service.notification.Condition c) { if (c != null) zenState.put(id, c.state); }
    @Override public synchronized int getAutomaticZenRuleState(String id) {
        if (!zenRules.containsKey(id)) return android.service.notification.Condition.STATE_UNKNOWN;   // 本物と同じ（無い決まり）
        Integer v = zenState.get(id); return v == null ? android.service.notification.Condition.STATE_FALSE : v;
    }
    // おやすみモード: このアプリが決まりを変えてよい（iPad の上で動くアプリは 1 つだけなので許す）
    @Override public boolean isNotificationPolicyAccessGranted(String pkg) { return true; }
    @Override public synchronized void setInterruptionFilter(String pkg, int f, boolean fromUser) { filter = f; zenMode = f == android.app.NotificationManager.INTERRUPTION_FILTER_ALL ? 0 : 1; }
    @Override public synchronized int getZenMode() { return zenMode; }
    @Override public synchronized void setZenMode(int mode, android.net.Uri conditionId, String reason, boolean fromUser) { zenMode = mode; filter = mode == 0 ? 1 : 2; }
    @Override public synchronized int getInterruptionFilterFromListener(android.service.notification.INotificationListener token) { return filter; }
    @Override public synchronized android.app.NotificationManager.Policy getNotificationPolicy(String pkg) { return policy; }
    @Override public synchronized android.app.NotificationManager.Policy getConsolidatedNotificationPolicy() { return policy; }
    @Override public synchronized void setNotificationPolicy(String pkg, android.app.NotificationManager.Policy p, boolean fromUser) { if (p != null) policy = p; }
    @Override public synchronized String getNotificationDelegate(String pkg) { return delegate; }
    @Override public synchronized void setNotificationDelegate(String pkg, String d) { delegate = d; }
    @Override public boolean isNotificationListenerAccessGranted(android.content.ComponentName c) { return false; }   // 通知を読む係は動かせない
    @Override public boolean isPackagePaused(String pkg) { return false; }
    // 電話の着信の決まり: おやすみモードで無ければ鳴らす
    @Override public synchronized boolean matchesCallFilter(android.os.Bundle extras) { return zenMode == 0; }
    @Override public boolean shouldHideSilentStatusIcons(String pkg) { return false; }
    @Override public synchronized void updateNotificationChannelForPackage(String pkg, int uid, NotificationChannel c) { if (c != null) channels.put(c.getId(), c); }
    @Override public synchronized void updateNotificationChannelGroupForPackage(String pkg, int uid, NotificationChannelGroup g) { if (g != null) groups.put(g.getId(), g); }
    // --- step56k: 目立つ通知（promoted）にできるか: 本物は POST_PROMOTED_NOTIFICATIONS を宣言していて、利用者が止めていなければ true
    @Override public boolean canBePromoted(String pkg) {
        return pkg != null && pkg.equals(Sys.app("package")) && DefHit.declared("android.permission.POST_PROMOTED_NOTIFICATIONS");
    }
}
