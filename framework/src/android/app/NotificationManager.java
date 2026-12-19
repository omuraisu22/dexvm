package android.app;

import java.util.*;

/** DexVM 版。通知の種類は覚える。通知そのものは画面の下に短く出す（Host.toast） */
public class NotificationManager {
    public static final int IMPORTANCE_UNSPECIFIED = -1000, IMPORTANCE_NONE = 0, IMPORTANCE_MIN = 1, IMPORTANCE_LOW = 2,
        IMPORTANCE_DEFAULT = 3, IMPORTANCE_HIGH = 4, IMPORTANCE_MAX = 5;
    public static final int INTERRUPTION_FILTER_ALL = 1;
    public static final String ACTION_NOTIFICATION_POLICY_ACCESS_GRANTED_CHANGED = "android.app.action.NOTIFICATION_POLICY_ACCESS_GRANTED_CHANGED";
    private final LinkedHashMap<String, NotificationChannel> channels = new LinkedHashMap<>();
    private final LinkedHashMap<String, NotificationChannelGroup> groups = new LinkedHashMap<>();
    public NotificationManager() {}
    public void createNotificationChannel(NotificationChannel c) { channels.put(c.getId(), c); }
    public void createNotificationChannels(List<NotificationChannel> l) { for (NotificationChannel c : l) createNotificationChannel(c); }
    public NotificationChannel getNotificationChannel(String id) { return channels.get(id); }
    public NotificationChannel getNotificationChannel(String id, String conv) { return channels.get(id); }
    public List<NotificationChannel> getNotificationChannels() { return new ArrayList<>(channels.values()); }
    public void deleteNotificationChannel(String id) { channels.remove(id); }
    public void createNotificationChannelGroup(NotificationChannelGroup g) { groups.put(g.getId(), g); }
    public void createNotificationChannelGroups(List<NotificationChannelGroup> l) { for (NotificationChannelGroup g : l) createNotificationChannelGroup(g); }
    public NotificationChannelGroup getNotificationChannelGroup(String id) { return groups.get(id); }
    public List<NotificationChannelGroup> getNotificationChannelGroups() { return new ArrayList<>(groups.values()); }
    public void deleteNotificationChannelGroup(String id) { groups.remove(id); }
    public boolean areNotificationsEnabled() { return true; }
    public boolean areNotificationsPaused() { return false; }
    public int getImportance() { return IMPORTANCE_DEFAULT; }
    public int getCurrentInterruptionFilter() { return INTERRUPTION_FILTER_ALL; }
    public boolean isNotificationPolicyAccessGranted() { return false; }
    public boolean canUseFullScreenIntent() { return false; }
    public void notify(int id, Notification n) { notify(null, id, n); }
    public void notify(String tag, int id, Notification n) {}
    public void cancel(int id) {}
    public void cancel(String tag, int id) {}
    public void cancelAll() {}
}
