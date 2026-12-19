package dexvm.sys.jni;

import android.media.DexvmMedia;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaCrypto;
import android.os.IHwBinder;
import android.os.PersistableBundle;
import android.view.Surface;
import java.nio.ByteBuffer;
import java.util.Map;

/** android.media.MediaCodec の native（本物は libmedia_jni の android_media_MediaCodec.cpp）。中身は android.media.DexvmMedia */
public final class android_media_MediaCodec {
    public static void native_init() {}
    public static void native_setup(MediaCodec mc, String name, boolean nameIsType, boolean encoder, int pid, int uid) throws java.io.IOException {
        DexvmMedia.setup(mc, name, nameIsType, encoder);
    }
    public static void native_configure(MediaCodec mc, String[] keys, Object[] values, Surface s, MediaCrypto crypto, IHwBinder d, int flags) {
        DexvmMedia.configure(mc, keys, values, s, flags);
    }
    public static void native_setCallback(MediaCodec mc, MediaCodec.Callback cb) { DexvmMedia.setCallback(mc, cb); }
    public static void native_start(MediaCodec mc) { DexvmMedia.start(mc); }
    public static void native_stop(MediaCodec mc) { DexvmMedia.stop(mc); }
    public static void native_flush(MediaCodec mc) { DexvmMedia.flush(mc); }
    public static void native_reset(MediaCodec mc) { DexvmMedia.reset(mc); }
    public static void native_release(MediaCodec mc) { DexvmMedia.release(mc); }
    public static void native_finalize(MediaCodec mc) { DexvmMedia.release(mc); }
    public static int native_dequeueInputBuffer(MediaCodec mc, long timeoutUs) { return DexvmMedia.dequeueInput(mc, timeoutUs); }
    public static void native_queueInputBuffer(MediaCodec mc, int i, int off, int size, long timeUs, int flags) { DexvmMedia.queueInput(mc, i, off, size, timeUs, flags); }
    public static void native_queueSecureInputBuffer(MediaCodec mc, int i, int off, MediaCodec.CryptoInfo info, long timeUs, int flags) {
        DexvmMedia.queueSecureInput(mc, i, off, info, timeUs, flags);
    }
    public static int native_dequeueOutputBuffer(MediaCodec mc, MediaCodec.BufferInfo info, long timeoutUs) { return DexvmMedia.dequeueOutput(mc, info, timeoutUs); }
    public static void releaseOutputBuffer(MediaCodec mc, int i, boolean render, boolean updatePTS, long timeNs) { DexvmMedia.releaseOutput(mc, i, render, timeNs); }
    public static ByteBuffer[] getBuffers(MediaCodec mc, boolean input) { return null; }
    public static ByteBuffer getBuffer(MediaCodec mc, boolean input, int i) { return DexvmMedia.buffer(mc, input, i); }
    public static android.media.Image getImage(MediaCodec mc, boolean input, int i) { return null; }
    public static Map<String, Object> getFormatNative(MediaCodec mc, boolean input) { return DexvmMedia.format(mc, input); }
    public static Map<String, Object> getOutputFormatNative(MediaCodec mc, int i) { return DexvmMedia.format(mc, false); }
    public static void native_setSurface(MediaCodec mc, Surface s) { DexvmMedia.setSurface(mc, s); }
    public static void native_detachOutputSurface(MediaCodec mc) { DexvmMedia.setSurface(mc, null); }
    public static void setVideoScalingMode(MediaCodec mc, int mode) {}
    public static void setParameters(MediaCodec mc, String[] keys, Object[] values) {}
    public static void native_enableOnFrameRenderedListener(MediaCodec mc, boolean on) { DexvmMedia.enableFrameRendered(mc, on); }
    public static void native_enableOnFirstTunnelFrameReadyListener(MediaCodec mc, boolean on) {}
    public static String getCanonicalName(MediaCodec mc) { return DexvmMedia.canonicalName(mc); }
    public static MediaCodecInfo getOwnCodecInfo(MediaCodec mc) { return DexvmMedia.ownInfo(mc); }
    public static PersistableBundle native_getMetrics(MediaCodec mc) { return DexvmMedia.metrics(); }
    public static void native_setAudioPresentation(MediaCodec mc, int a, int b) {}
    public static void signalEndOfInputStream(MediaCodec mc) { throw new IllegalStateException("not an encoder"); }
    public static Surface createInputSurface(MediaCodec mc) { throw new IllegalStateException("not an encoder"); }
}
