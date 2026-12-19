package android.app;

import android.media.AudioAttributes;
import android.net.Uri;

/** 通知の種類。DexVM では覚えるだけ */
public final class NotificationChannel implements android.os.Parcelable {
    public static final String DEFAULT_CHANNEL_ID = "miscellaneous";
    private final String id; private CharSequence name; private int importance;
    private String desc, group, conv, parentId;
    private boolean lights, vibration, badge = true, bypass;
    private int light, lockscreen = -1000;
    private long[] vib; private Uri sound; private AudioAttributes audio;
    public NotificationChannel(String id, CharSequence name, int importance) { this.id = id; this.name = name; this.importance = importance; }
    public String getId() { return id; }
    public CharSequence getName() { return name; }
    public void setName(CharSequence n) { name = n; }
    public int getImportance() { return importance; }
    public void setImportance(int i) { importance = i; }
    public String getDescription() { return desc; }
    public void setDescription(String d) { desc = d; }
    public String getGroup() { return group; }
    public void setGroup(String g) { group = g; }
    public void setShowBadge(boolean b) { badge = b; }
    public boolean canShowBadge() { return badge; }
    public void enableLights(boolean b) { lights = b; }
    public boolean shouldShowLights() { return lights; }
    public void setLightColor(int c) { light = c; }
    public int getLightColor() { return light; }
    public void enableVibration(boolean b) { vibration = b; }
    public boolean shouldVibrate() { return vibration; }
    public void setVibrationPattern(long[] p) { vib = p; }
    public long[] getVibrationPattern() { return vib; }
    public void setSound(Uri s, AudioAttributes a) { sound = s; audio = a; }
    public Uri getSound() { return sound; }
    public AudioAttributes getAudioAttributes() { return audio; }
    public void setBypassDnd(boolean b) { bypass = b; }
    public boolean canBypassDnd() { return bypass; }
    public void setLockscreenVisibility(int v) { lockscreen = v; }
    public int getLockscreenVisibility() { return lockscreen; }
    public void setConversationId(String p, String c) { parentId = p; conv = c; }
    public String getConversationId() { return conv; }
    public String getParentChannelId() { return parentId; }
    public boolean isImportantConversation() { return false; }
    public boolean canBubble() { return false; }
    public void setAllowBubbles(boolean b) {}
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
