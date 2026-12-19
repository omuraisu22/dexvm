package dexvm.sys.jni;

import java.util.ArrayList;

/**
 * android.media.AudioSystem の native（本物は AudioFlinger・AudioPolicyService への頼み）。
 * ここに無いメソッドは「成功（0）」を返す（dexvm の jni の決まり）。
 */
public final class android_media_AudioSystem {
    public static int checkAudioFlinger() { return 0; }
    public static int listAudioPorts(ArrayList ports, int[] generation) { if (generation != null && generation.length > 0) generation[0] = 1; return 0; }
    public static int listAudioPatches(ArrayList patches, int[] generation) { if (generation != null && generation.length > 0) generation[0] = 1; return 0; }
    public static int getPrimaryOutputSamplingRate() { return 48000; }
    public static int getPrimaryOutputFrameCount() { return 960; }
    public static int getOutputLatency(int stream) { return 40; }
    public static int native_getMaxChannelCount() { return 8; }
    public static int native_getMaxSampleRate() { return 192000; }
    public static int native_getMinSampleRate() { return 4000; }
    public static float getMasterVolume() { return 1f; }
    public static float getMasterBalance() { return 0f; }
    public static String getParameters(String keys) { return ""; }
    private static int next = 1;
    public static synchronized int newAudioSessionId() { return ++next * 8 + 1; }
    public static synchronized int newAudioPlayerId() { return ++next; }
    public static synchronized int newAudioRecorderId() { return ++next; }
    public static int getStreamVolumeIndex(int stream, int device) { return 10; }
    public static int getDeviceConnectionState(int device, String address) { return device == 2 ? 1 : 0; }   // スピーカーだけつながっている
    public static int native_get_offload_support(int encoding, int rate, Object a, int b) { return 0; }
}
