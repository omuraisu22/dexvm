package android.media;

/** 再生の速さと高さ */
public final class PlaybackParams implements android.os.Parcelable {
    public static final int AUDIO_FALLBACK_MODE_DEFAULT = 0, AUDIO_FALLBACK_MODE_MUTE = 1, AUDIO_FALLBACK_MODE_FAIL = 2;
    private float speed = 1f, pitch = 1f;
    private int fallback = AUDIO_FALLBACK_MODE_DEFAULT;
    private boolean hasSpeed, hasPitch;
    public PlaybackParams() {}
    public PlaybackParams allowDefaults() { hasSpeed = true; hasPitch = true; return this; }
    public PlaybackParams setSpeed(float s) { speed = s; hasSpeed = true; return this; }
    public float getSpeed() { if (!hasSpeed) throw new IllegalStateException("speed not set"); return speed; }
    public PlaybackParams setPitch(float p) {
        if (p < 0f) throw new IllegalArgumentException("pitch must not be negative");
        pitch = p; hasPitch = true; return this;
    }
    public float getPitch() { if (!hasPitch) throw new IllegalStateException("pitch not set"); return pitch; }
    public PlaybackParams setAudioFallbackMode(int m) { fallback = m; return this; }
    public int getAudioFallbackMode() { return fallback; }
    float speedOr1() { return hasSpeed ? speed : 1f; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final Creator<PlaybackParams> CREATOR = new Creator<PlaybackParams>() {
        public PlaybackParams createFromParcel(android.os.Parcel p) { return new PlaybackParams(); }
        public PlaybackParams[] newArray(int n) { return new PlaybackParams[n]; }
    };
}
