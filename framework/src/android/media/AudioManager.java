package android.media;
public class AudioManager {
    public static final int STREAM_VOICE_CALL = 0, STREAM_SYSTEM = 1, STREAM_RING = 2, STREAM_MUSIC = 3, STREAM_ALARM = 4, STREAM_NOTIFICATION = 5;
    public static final int AUDIOFOCUS_GAIN = 1, AUDIOFOCUS_GAIN_TRANSIENT = 2, AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK = 3, AUDIOFOCUS_LOSS = -1,
        AUDIOFOCUS_LOSS_TRANSIENT = -2, AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK = -3, AUDIOFOCUS_NONE = 0,
        AUDIOFOCUS_REQUEST_FAILED = 0, AUDIOFOCUS_REQUEST_GRANTED = 1, AUDIOFOCUS_REQUEST_DELAYED = 2;
    public static final int ADJUST_RAISE = 1, ADJUST_LOWER = -1, ADJUST_SAME = 0, FLAG_SHOW_UI = 1;
    public static final int RINGER_MODE_SILENT = 0, RINGER_MODE_VIBRATE = 1, RINGER_MODE_NORMAL = 2, MODE_NORMAL = 0;
    public static final int GET_DEVICES_INPUTS = 1, GET_DEVICES_OUTPUTS = 2, GET_DEVICES_ALL = 3, ERROR = -1, AUDIO_SESSION_ID_GENERATE = 0;
    public static final String ACTION_AUDIO_BECOMING_NOISY = "android.media.AUDIO_BECOMING_NOISY", ACTION_HDMI_AUDIO_PLUG = "android.media.action.HDMI_AUDIO_PLUG",
        PROPERTY_OUTPUT_SAMPLE_RATE = "android.media.property.OUTPUT_SAMPLE_RATE", PROPERTY_OUTPUT_FRAMES_PER_BUFFER = "android.media.property.OUTPUT_FRAMES_PER_BUFFER";
    private final int[] vol = { 5, 7, 5, 10, 6, 5, 5, 5, 5, 5, 5 };
    private int nextSession = 1;
    public interface OnAudioFocusChangeListener { void onAudioFocusChange(int c); }
    public AudioManager() {}
    public int getStreamVolume(int s) { return vol[s]; }
    public int getStreamMaxVolume(int s) { return 15; }
    public int getStreamMinVolume(int s) { return 0; }
    public void setStreamVolume(int s, int v, int f) { vol[s] = Math.max(0, Math.min(15, v)); }
    public void adjustStreamVolume(int s, int d, int f) { setStreamVolume(s, vol[s] + d, f); }
    public void adjustVolume(int d, int f) { adjustStreamVolume(STREAM_MUSIC, d, f); }
    public void adjustSuggestedStreamVolume(int d, int s, int f) { adjustStreamVolume(s == Integer.MIN_VALUE ? STREAM_MUSIC : s, d, f); }
    public boolean isStreamMute(int s) { return vol[s] == 0; }
    public boolean isVolumeFixed() { return false; }
    private final int[] muted = new int[12];
    /** 消音（前の音量を覚えておいて、戻すときに使う） */
    public void setStreamMute(int s, boolean on) {
        if (on) { if (vol[s] > 0) { muted[s] = vol[s]; vol[s] = 0; } }
        else if (vol[s] == 0 && muted[s] > 0) { vol[s] = muted[s]; muted[s] = 0; }
    }
    public static final int PLAYBACK_OFFLOAD_NOT_SUPPORTED = 0, PLAYBACK_OFFLOAD_SUPPORTED = 1, PLAYBACK_OFFLOAD_GAPLESS_SUPPORTED = 2;
    public static boolean isOffloadedPlaybackSupported(AudioFormat f, AudioAttributes a) { return false; }
    public static int getPlaybackOffloadSupport(AudioFormat f, AudioAttributes a) { return PLAYBACK_OFFLOAD_NOT_SUPPORTED; }
    public int requestAudioFocus(OnAudioFocusChangeListener l, int s, int d) { return AUDIOFOCUS_REQUEST_GRANTED; }
    public int requestAudioFocus(AudioFocusRequest r) { return AUDIOFOCUS_REQUEST_GRANTED; }
    public int abandonAudioFocus(OnAudioFocusChangeListener l) { return AUDIOFOCUS_REQUEST_GRANTED; }
    public int abandonAudioFocusRequest(AudioFocusRequest r) { return AUDIOFOCUS_REQUEST_GRANTED; }
    public boolean isMusicActive() { return false; }
    public int getRingerMode() { return RINGER_MODE_NORMAL; }
    public int getMode() { return MODE_NORMAL; }
    public boolean isSpeakerphoneOn() { return true; }
    public boolean isBluetoothA2dpOn() { return false; }
    public boolean isWiredHeadsetOn() { return false; }
    public String getProperty(String k) { return PROPERTY_OUTPUT_SAMPLE_RATE.equals(k) ? "48000" : PROPERTY_OUTPUT_FRAMES_PER_BUFFER.equals(k) ? "256" : null; }
    public AudioDeviceInfo[] getDevices(int f) { return new AudioDeviceInfo[0]; }
    public void registerAudioDeviceCallback(AudioDeviceCallback c, android.os.Handler h) {}
    public void unregisterAudioDeviceCallback(AudioDeviceCallback c) {}
    public int generateAudioSessionId() { return nextSession++; }
    public void playSoundEffect(int e) {}
    public void playSoundEffect(int e, float v) {}
    public void registerMediaButtonEventReceiver(android.content.ComponentName c) {}
    public void unregisterMediaButtonEventReceiver(android.content.ComponentName c) {}
}
