package android.media;

/** 音の使いみち（音楽・通知など）の印 */
public final class AudioAttributes implements android.os.Parcelable {
    public static final int CONTENT_TYPE_UNKNOWN = 0, CONTENT_TYPE_SPEECH = 1, CONTENT_TYPE_MUSIC = 2, CONTENT_TYPE_MOVIE = 3, CONTENT_TYPE_SONIFICATION = 4;
    public static final int USAGE_UNKNOWN = 0, USAGE_MEDIA = 1, USAGE_VOICE_COMMUNICATION = 2, USAGE_ALARM = 4, USAGE_NOTIFICATION = 5,
        USAGE_NOTIFICATION_RINGTONE = 6, USAGE_NOTIFICATION_EVENT = 10, USAGE_ASSISTANCE_ACCESSIBILITY = 11, USAGE_ASSISTANCE_NAVIGATION_GUIDANCE = 12,
        USAGE_ASSISTANCE_SONIFICATION = 13, USAGE_GAME = 14, USAGE_ASSISTANT = 16;
    public static final int FLAG_AUDIBILITY_ENFORCED = 1, FLAG_HW_AV_SYNC = 16, FLAG_LOW_LATENCY = 256;
    public static final int ALLOW_CAPTURE_BY_ALL = 1, ALLOW_CAPTURE_BY_SYSTEM = 2, ALLOW_CAPTURE_BY_NONE = 3;
    public static final int SPATIALIZATION_BEHAVIOR_AUTO = 0, SPATIALIZATION_BEHAVIOR_NEVER = 1;
    private int usage, content, flags, capture = ALLOW_CAPTURE_BY_ALL, spat;
    private AudioAttributes() {}
    public int getUsage() { return usage; }
    public int getContentType() { return content; }
    public int getFlags() { return flags; }
    public int getAllowedCapturePolicy() { return capture; }
    public int getSpatializationBehavior() { return spat; }
    public int getVolumeControlStream() { return 3; }
    public boolean equals(Object o) {
        if (!(o instanceof AudioAttributes)) return false;
        AudioAttributes a = (AudioAttributes) o;
        return a.usage == usage && a.content == content && a.flags == flags && a.capture == capture && a.spat == spat;
    }
    public int hashCode() { return ((usage * 31 + content) * 31 + flags) * 31 + capture; }
    public String toString() { return "AudioAttributes: usage=" + usage + " content=" + content + " flags=0x" + Integer.toHexString(flags); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final class Builder {
        private final AudioAttributes a = new AudioAttributes();
        public Builder() {}
        public Builder(AudioAttributes o) { a.usage = o.usage; a.content = o.content; a.flags = o.flags; a.capture = o.capture; a.spat = o.spat; }
        public Builder setUsage(int u) { a.usage = u; return this; }
        public Builder setContentType(int c) { a.content = c; return this; }
        public Builder setFlags(int f) { a.flags |= f; return this; }
        public Builder setLegacyStreamType(int s) { return this; }
        public Builder setAllowedCapturePolicy(int p) { a.capture = p; return this; }
        public Builder setSpatializationBehavior(int b) { a.spat = b; return this; }
        public Builder setHapticChannelsMuted(boolean m) { return this; }
        public AudioAttributes build() { AudioAttributes r = new AudioAttributes(); r.usage = a.usage; r.content = a.content; r.flags = a.flags; r.capture = a.capture; r.spat = a.spat; return r; }
    }
}
