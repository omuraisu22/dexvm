package dexvm.sys.jni;

import android.media.AudioFormat;
import android.media.AudioTrack;
import android.media.DexvmMedia;
import android.media.PlaybackParams;
import android.os.Parcel;
import android.os.PersistableBundle;
import java.nio.ByteBuffer;

/** android.media.AudioTrack の native（本物は android_media_AudioTrack.cpp → AudioFlinger）。音はページの Web Audio */
public final class android_media_AudioTrack {
    public static int native_setup(AudioTrack at, Object weakThis, Object attributes, int[] sampleRate, Object channelMasks, int encoding, int bufBytes, int mode,
                                   int[] session, Parcel attribution, long nativeTrack, boolean offload, int encapsulation, Object tuner, String pkg, String extra) {
        return DexvmMedia.trackSetup(at, sampleRate, (AudioFormat.ChannelMasks) channelMasks, encoding, bufBytes, mode, session);
    }
    public static void native_setPlayerIId(AudioTrack at, int piid) {}
    public static void native_enableDeviceCallback(AudioTrack at) {}
    public static void native_disableDeviceCallback(AudioTrack at) {}
    public static int native_get_min_buff_size(int rate, int ch, int encoding) { return DexvmMedia.minBufferSize(rate, ch, encoding); }
    public static int native_get_output_sample_rate(int stream) { return 48000; }
    public static void native_start(AudioTrack at) { DexvmMedia.trackStart(at); }
    public static void native_pause(AudioTrack at) { DexvmMedia.trackPause(at); }
    public static void native_stop(AudioTrack at) { DexvmMedia.trackStop(at); }
    public static void native_flush(AudioTrack at) { DexvmMedia.trackFlush(at); }
    public static void native_release(AudioTrack at) { DexvmMedia.trackRelease(at); }
    public static void native_finalize(AudioTrack at) { DexvmMedia.trackRelease(at); }
    public static int native_write_byte(AudioTrack at, byte[] b, int off, int size, int format, boolean blocking) { return DexvmMedia.trackWrite(at, b, off, size, format, blocking); }
    public static int native_write_short(AudioTrack at, short[] b, int off, int size, int format, boolean blocking) { return DexvmMedia.trackWriteShort(at, b, off, size, blocking); }
    public static int native_write_float(AudioTrack at, float[] b, int off, int size, int format, boolean blocking) { return DexvmMedia.trackWriteFloat(at, b, off, size, blocking); }
    public static int native_write_native_bytes(AudioTrack at, ByteBuffer buf, int pos, int size, int format, boolean blocking) { return DexvmMedia.trackWriteBuffer(at, buf, pos, size, format, blocking); }
    public static int native_get_position(AudioTrack at) { return DexvmMedia.trackPosition(at); }
    public static int native_get_timestamp(AudioTrack at, long[] out) { return DexvmMedia.trackTimestamp(at, out); }
    public static int native_get_latency(AudioTrack at) { return DexvmMedia.trackLatency(at); }
    public static void native_setVolume(AudioTrack at, float l, float r) { DexvmMedia.trackVolume(at, l, r); }
    public static int native_get_playback_rate(AudioTrack at) { return DexvmMedia.trackRate(at); }
    public static int native_set_playback_rate(AudioTrack at, int rate) { return 0; }
    public static PlaybackParams native_get_playback_params(AudioTrack at) { return new PlaybackParams().setSpeed(1f).setPitch(1f); }
    public static void native_set_playback_params(AudioTrack at, PlaybackParams p) {}
    public static int native_get_buffer_size_frames(AudioTrack at) { return DexvmMedia.trackBufferFrames(at); }
    public static int native_get_buffer_capacity_frames(AudioTrack at) { return DexvmMedia.trackBufferFrames(at); }
    public static int native_set_buffer_size_frames(AudioTrack at, int frames) { return DexvmMedia.trackBufferFrames(at); }
    public static int native_getStartThresholdInFrames(AudioTrack at) { return DexvmMedia.trackBufferFrames(at); }
    public static int native_setStartThresholdInFrames(AudioTrack at, int frames) { return frames; }
    public static int[] native_getRoutedDeviceIds(AudioTrack at) { return new int[0]; }
    public static PersistableBundle native_getMetrics(AudioTrack at) { return new PersistableBundle(); }
    public static boolean native_setOutputDevice(AudioTrack at, int id) { return true; }
}
