package android.app;

import android.os.Bundle;
import java.util.ArrayList;

/** DexVM 版の通知。中身を覚えるだけ（NotificationManager が画面に短く出す） */
public class Notification implements android.os.Parcelable {
    public static final android.media.AudioAttributes AUDIO_ATTRIBUTES_DEFAULT = new android.media.AudioAttributes.Builder().setContentType(4).setUsage(5).build();
    public static final String EXTRA_TITLE = "android.title", EXTRA_TEXT = "android.text", EXTRA_SUB_TEXT = "android.subText",
        EXTRA_BIG_TEXT = "android.bigText", EXTRA_TITLE_BIG = "android.title.big", EXTRA_PROGRESS = "android.progress",
        EXTRA_PROGRESS_MAX = "android.progressMax", EXTRA_PROGRESS_INDETERMINATE = "android.progressIndeterminate",
        EXTRA_TEXT_LINES = "android.textLines", EXTRA_SUMMARY_TEXT = "android.summaryText", EXTRA_MEDIA_SESSION = "android.mediaSession";
    public static final int FLAG_SHOW_LIGHTS = 1, FLAG_ONGOING_EVENT = 2, FLAG_INSISTENT = 4, FLAG_ONLY_ALERT_ONCE = 8,
        FLAG_AUTO_CANCEL = 16, FLAG_NO_CLEAR = 32, FLAG_FOREGROUND_SERVICE = 64, FLAG_HIGH_PRIORITY = 128, FLAG_LOCAL_ONLY = 256, FLAG_GROUP_SUMMARY = 512;
    public static final int DEFAULT_ALL = -1, DEFAULT_SOUND = 1, DEFAULT_VIBRATE = 2, DEFAULT_LIGHTS = 4;
    public static final int PRIORITY_DEFAULT = 0, PRIORITY_LOW = -1, PRIORITY_MIN = -2, PRIORITY_HIGH = 1, PRIORITY_MAX = 2;
    public static final int VISIBILITY_PUBLIC = 1, VISIBILITY_PRIVATE = 0, VISIBILITY_SECRET = -1;
    public static final int COLOR_DEFAULT = 0, STREAM_DEFAULT = -1, BADGE_ICON_NONE = 0, BADGE_ICON_SMALL = 1, BADGE_ICON_LARGE = 2;
    public static final int GROUP_ALERT_ALL = 0, GROUP_ALERT_SUMMARY = 1, GROUP_ALERT_CHILDREN = 2;
    public static final String CATEGORY_SERVICE = "service", CATEGORY_PROGRESS = "progress", CATEGORY_TRANSPORT = "transport", CATEGORY_ERROR = "err";
    public long when = System.currentTimeMillis();
    public int icon, iconLevel, number, defaults, flags, ledARGB, ledOnMS, ledOffMS, color, priority, visibility, audioStreamType = -1;
    public android.app.PendingIntent contentIntent, deleteIntent, fullScreenIntent;
    public CharSequence tickerText;
    public android.widget.RemoteViews contentView, bigContentView, headsUpContentView;
    public android.net.Uri sound;
    public android.media.AudioAttributes audioAttributes = AUDIO_ATTRIBUTES_DEFAULT;
    public long[] vibrate;
    public Bundle extras = new Bundle();
    public String category;
    public Notification publicVersion;
    public Action[] actions;
    String group, channelId;
    public Notification() {}
    public String getGroup() { return group; }
    public String getChannelId() { return channelId; }
    public String getSortKey() { return null; }
    public long getTimeoutAfter() { return 0; }
    public int getBadgeIconType() { return 0; }
    public String getShortcutId() { return null; }
    public int getGroupAlertBehavior() { return 0; }
    public android.graphics.drawable.Icon getSmallIcon() { return null; }
    public android.graphics.drawable.Icon getLargeIcon() { return null; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}

    public static class Builder {
        final Notification n = new Notification();
        final ArrayList<Action> actions = new ArrayList<>();
        Style style; String group, channelId;
        public Builder(android.content.Context c) {}
        public Builder(android.content.Context c, String channel) { channelId = channel; }
        void flag(int f, boolean on) { if (on) n.flags |= f; else n.flags &= ~f; }
        public Bundle getExtras() { return n.extras; }
        public Builder addAction(android.app.Notification.Action a0) { actions.add(a0); return this; }
        public Builder addPerson(java.lang.String a0) { return this; }
        public Builder setAllowSystemGeneratedContextualActions(boolean a0) { return this; }
        public Builder setAutoCancel(boolean a0) { flag(FLAG_AUTO_CANCEL, a0); return this; }
        public Builder setBadgeIconType(int a0) { return this; }
        public Builder setBubbleMetadata(android.app.Notification.BubbleMetadata a0) { return this; }
        public Builder setCategory(java.lang.String a0) { n.category = a0; return this; }
        public Builder setColor(int a0) { n.color = a0; return this; }
        public Builder setColorized(boolean a0) { return this; }
        public Builder setContent(android.widget.RemoteViews a0) { n.contentView = a0; return this; }
        public Builder setContentInfo(java.lang.CharSequence a0) { return this; }
        public Builder setContentIntent(android.app.PendingIntent a0) { n.contentIntent = a0; return this; }
        public Builder setContentText(java.lang.CharSequence a0) { n.extras.putCharSequence(EXTRA_TEXT, a0); return this; }
        public Builder setContentTitle(java.lang.CharSequence a0) { n.extras.putCharSequence(EXTRA_TITLE, a0); return this; }
        public Builder setDefaults(int a0) { n.defaults = a0; return this; }
        public Builder setDeleteIntent(android.app.PendingIntent a0) { n.deleteIntent = a0; return this; }
        public Builder setExtras(android.os.Bundle a0) { if (a0 != null) n.extras.putAll(a0); return this; }
        public Builder setForegroundServiceBehavior(int a0) { return this; }
        public Builder setFullScreenIntent(android.app.PendingIntent a0, boolean a1) { return this; }
        public Builder setGroup(java.lang.String a0) { group = a0; return this; }
        public Builder setGroupAlertBehavior(int a0) { return this; }
        public Builder setGroupSummary(boolean a0) { flag(FLAG_GROUP_SUMMARY, a0); return this; }
        public Builder setLargeIcon(android.graphics.drawable.Icon a0) { return this; }
        public Builder setLights(int a0, int a1, int a2) { return this; }
        public Builder setLocalOnly(boolean a0) { return this; }
        public Builder setNumber(int a0) { n.number = a0; return this; }
        public Builder setOngoing(boolean a0) { flag(FLAG_ONGOING_EVENT, a0); return this; }
        public Builder setOnlyAlertOnce(boolean a0) { flag(FLAG_ONLY_ALERT_ONCE, a0); return this; }
        public Builder setPriority(int a0) { n.priority = a0; return this; }
        public Builder setProgress(int a0, int a1, boolean a2) { n.extras.putInt(EXTRA_PROGRESS, a1); n.extras.putInt(EXTRA_PROGRESS_MAX, a0); n.extras.putBoolean(EXTRA_PROGRESS_INDETERMINATE, a2); return this; }
        public Builder setPublicVersion(android.app.Notification a0) { return this; }
        public Builder setRemoteInputHistory(java.lang.CharSequence[] a0) { return this; }
        public Builder setSettingsText(java.lang.CharSequence a0) { return this; }
        public Builder setShortCriticalText(java.lang.String a0) { return this; }
        public Builder setShortcutId(java.lang.String a0) { return this; }
        public Builder setShowWhen(boolean a0) { return this; }
        public Builder setSmallIcon(int a0, int a1) { return this; }
        public Builder setSortKey(java.lang.String a0) { return this; }
        public Builder setSound(android.net.Uri a0) { n.sound = a0; return this; }
        public Builder setSound(android.net.Uri a0, android.media.AudioAttributes a1) { n.sound = a0; return this; }
        public Builder setStyle(android.app.Notification.Style a0) { style = a0; if (a0 != null) a0.setBuilder(this); return this; }
        public Builder setSubText(java.lang.CharSequence a0) { n.extras.putCharSequence(EXTRA_SUB_TEXT, a0); return this; }
        public Builder setTicker(java.lang.CharSequence a0, android.widget.RemoteViews a1) { return this; }
        public Builder setTimeoutAfter(long a0) { return this; }
        public Builder setUsesChronometer(boolean a0) { return this; }
        public Builder setVibrate(long[] a0) { n.vibrate = a0; return this; }
        public Builder setVisibility(int a0) { n.visibility = a0; return this; }
        public Builder setWhen(long a0) { n.when = a0; return this; }
        public Builder setSmallIcon(android.graphics.drawable.Icon a0) { return this; }
        public Builder setLargeIcon(android.graphics.Bitmap a0) { return this; }
        public Builder setChannelId(java.lang.String a0) { channelId = a0; return this; }
        public Builder setChronometerCountDown(boolean a0) { return this; }
        public Builder setCustomContentView(android.widget.RemoteViews a0) { return this; }
        public Builder setCustomBigContentView(android.widget.RemoteViews a0) { return this; }
        public Builder setCustomHeadsUpContentView(android.widget.RemoteViews a0) { return this; }
        public Builder setActions(android.app.Notification.Action[] a0) { return this; }
        public Builder addExtras(android.os.Bundle a0) { if (a0 != null) n.extras.putAll(a0); return this; }
        public Notification build() {
            n.group = group; n.channelId = channelId;
            n.actions = actions.toArray(new Action[0]);
            if (style != null) style.apply(n);
            return n;
        }
        public Notification getNotification() { return build(); }
    }

    public static class Action implements android.os.Parcelable {
        public int icon; public CharSequence title; public android.app.PendingIntent actionIntent;
        final Bundle extras = new Bundle();
        public Action(int icon, CharSequence title, android.app.PendingIntent intent) { this.icon = icon; this.title = title; this.actionIntent = intent; }
        public Bundle getExtras() { return extras; }
        public android.graphics.drawable.Icon getIcon() { return null; }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
        public static final class Builder {
            final Action a;
            public Builder(android.graphics.drawable.Icon icon, CharSequence title, android.app.PendingIntent intent) { a = new Action(0, title, intent); }
            public Builder(int icon, CharSequence title, android.app.PendingIntent intent) { a = new Action(icon, title, intent); }
            public Builder(Action o) { a = new Action(o.icon, o.title, o.actionIntent); }
            Bundle extras() { return a.extras; }
        public Builder addExtras(android.os.Bundle a0) { if (a0 != null) a.extras.putAll(a0); return this; }
        public Builder setAllowGeneratedReplies(boolean a0) { return this; }
        public Builder setAuthenticationRequired(boolean a0) { return this; }
        public Builder setContextual(boolean a0) { return this; }
        public Builder setEmphasisHint(int a0) { return this; }
        public Builder setSemanticAction(int a0) { return this; }
        public Builder setStyleHint(int a0) { return this; }
            public Builder addRemoteInput(Object r) { return this; }
            public Action build() { return a; }
        }
    }

    public static final class BubbleMetadata { private BubbleMetadata() {} }

    public static abstract class Style {
        Builder b;
        public Style() {}
        public void setBuilder(Builder x) { b = x; }
        void apply(Notification n) {}
        public Notification build() { return b == null ? null : b.build(); }
    }
    public static class BigTextStyle extends Style {
        CharSequence big, title;
        public BigTextStyle() {}
        public BigTextStyle(Builder x) { setBuilder(x); }
        public BigTextStyle bigText(CharSequence t) { big = t; return this; }
        public BigTextStyle setBigContentTitle(CharSequence t) { title = t; return this; }
        public BigTextStyle setSummaryText(CharSequence t) { return this; }
        void apply(Notification n) { if (big != null) n.extras.putCharSequence(EXTRA_BIG_TEXT, big); if (title != null) n.extras.putCharSequence(EXTRA_TITLE_BIG, title); }
    }
    public static class InboxStyle extends Style {
        final ArrayList<CharSequence> lines = new ArrayList<>();
        public InboxStyle() {}
        public InboxStyle(Builder x) { setBuilder(x); }
        public InboxStyle addLine(CharSequence l) { lines.add(l); return this; }
        public InboxStyle setBigContentTitle(CharSequence t) { return this; }
        public InboxStyle setSummaryText(CharSequence t) { return this; }
    }
    public static class BigPictureStyle extends Style {
        public BigPictureStyle() {}
        public BigPictureStyle(Builder x) { setBuilder(x); }
        public BigPictureStyle bigPicture(android.graphics.Bitmap b) { return this; }
        public BigPictureStyle setBigContentTitle(CharSequence t) { return this; }
        public BigPictureStyle setSummaryText(CharSequence t) { return this; }
    }
    public static class DecoratedCustomViewStyle extends Style { public DecoratedCustomViewStyle() {} }
    public static class MediaStyle extends Style {
        public MediaStyle() {}
        public MediaStyle(Builder x) { setBuilder(x); }
        public MediaStyle setMediaSession(android.media.session.MediaSession.Token t) { return this; }
        public MediaStyle setShowActionsInCompactView(int... a) { return this; }
        public MediaStyle setRemotePlaybackInfo(CharSequence n, int i, android.app.PendingIntent p) { return this; }
    }
}
