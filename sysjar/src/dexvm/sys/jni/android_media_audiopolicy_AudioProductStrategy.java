package dexvm.sys.jni;

import android.media.AudioAttributes;

/** android.media.audiopolicy.AudioProductStrategy の native。音の出し方の組み分けは持たないので、昔の音の種類（stream）と用途（usage）を決まった表で行き来させる */
public final class android_media_audiopolicy_AudioProductStrategy {
    // stream → {usage, contentType}（AOSP の audio_policy の既定の表と同じ組み合わせ）
    private static final int[][] MAP = {
        {AudioAttributes.USAGE_VOICE_COMMUNICATION, AudioAttributes.CONTENT_TYPE_SPEECH},         // 0 VOICE_CALL
        {AudioAttributes.USAGE_ASSISTANCE_SONIFICATION, AudioAttributes.CONTENT_TYPE_SONIFICATION}, // 1 SYSTEM
        {AudioAttributes.USAGE_NOTIFICATION_RINGTONE, AudioAttributes.CONTENT_TYPE_SONIFICATION},   // 2 RING
        {AudioAttributes.USAGE_MEDIA, AudioAttributes.CONTENT_TYPE_MUSIC},                          // 3 MUSIC
        {AudioAttributes.USAGE_ALARM, AudioAttributes.CONTENT_TYPE_SONIFICATION},                   // 4 ALARM
        {AudioAttributes.USAGE_NOTIFICATION, AudioAttributes.CONTENT_TYPE_SONIFICATION},            // 5 NOTIFICATION
        {AudioAttributes.USAGE_VOICE_COMMUNICATION, AudioAttributes.CONTENT_TYPE_SPEECH},         // 6 BLUETOOTH_SCO
        {AudioAttributes.USAGE_ASSISTANCE_SONIFICATION, AudioAttributes.CONTENT_TYPE_SONIFICATION}, // 7 SYSTEM_ENFORCED
        {AudioAttributes.USAGE_VOICE_COMMUNICATION_SIGNALLING, AudioAttributes.CONTENT_TYPE_SONIFICATION}, // 8 DTMF
        {AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY, AudioAttributes.CONTENT_TYPE_SPEECH},    // 9 TTS
        {AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY, AudioAttributes.CONTENT_TYPE_SPEECH},    // 10 ACCESSIBILITY
        {AudioAttributes.USAGE_ASSISTANT, AudioAttributes.CONTENT_TYPE_SPEECH},                   // 11 ASSISTANT
    };

    public static int native_get_audio_attributes_for_legacy_stream(int stream, AudioAttributes.Builder b) {
        int[] m = stream >= 0 && stream < MAP.length ? MAP[stream] : MAP[3];
        b.setUsage(m[0]).setContentType(m[1]);
        return 0;
    }

    public static int native_get_legacy_stream_for_audio_attributes(AudioAttributes a) {
        switch (a.getUsage()) {
            case AudioAttributes.USAGE_VOICE_COMMUNICATION: return 0;
            case AudioAttributes.USAGE_VOICE_COMMUNICATION_SIGNALLING: return 8;
            case AudioAttributes.USAGE_ASSISTANCE_SONIFICATION: return 1;
            case AudioAttributes.USAGE_NOTIFICATION_RINGTONE: return 2;
            case AudioAttributes.USAGE_ALARM: return 4;
            case AudioAttributes.USAGE_NOTIFICATION:
            case AudioAttributes.USAGE_NOTIFICATION_EVENT:
            case AudioAttributes.USAGE_NOTIFICATION_COMMUNICATION_REQUEST:
            case AudioAttributes.USAGE_NOTIFICATION_COMMUNICATION_INSTANT:
            case AudioAttributes.USAGE_NOTIFICATION_COMMUNICATION_DELAYED: return 5;
            case AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY: return 10;
            case AudioAttributes.USAGE_ASSISTANT: return 11;
            default: return 3;
        }
    }

    public static int native_list_audio_product_strategies(java.util.ArrayList<?> out) { return 0; }
}
