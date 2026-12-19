package android.media;

import android.os.Bundle;
import android.os.Handler;
import android.os.PersistableBundle;
import android.view.Surface;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayDeque;

/**
 * 音や動画の変換器。中身の変換は画面の WebCodecs（media.js の DexCodec）がする。
 * 入れ物（ByteBuffer）を渡して、変換できたものを受け取る「同期のやりかた」を本物どおりに動かす。
 */
public final class MediaCodec {
    public static final int BUFFER_FLAG_KEY_FRAME = 1, BUFFER_FLAG_SYNC_FRAME = 1, BUFFER_FLAG_CODEC_CONFIG = 2,
        BUFFER_FLAG_END_OF_STREAM = 4, BUFFER_FLAG_PARTIAL_FRAME = 8, BUFFER_FLAG_MUXER_DATA = 16, BUFFER_FLAG_DECODE_ONLY = 32;
    public static final int INFO_TRY_AGAIN_LATER = -1, INFO_OUTPUT_FORMAT_CHANGED = -2, INFO_OUTPUT_BUFFERS_CHANGED = -3;
    public static final int CONFIGURE_FLAG_ENCODE = 1, CONFIGURE_FLAG_USE_BLOCK_MODEL = 2, CONFIGURE_FLAG_USE_CRYPTO_ASYNC = 4;
    public static final int VIDEO_SCALING_MODE_SCALE_TO_FIT = 1, VIDEO_SCALING_MODE_SCALE_TO_FIT_WITH_CROPPING = 2;
    public static final int CRYPTO_MODE_UNENCRYPTED = 0, CRYPTO_MODE_AES_CTR = 1, CRYPTO_MODE_AES_CBC = 2;
    public static final String PARAMETER_KEY_REQUEST_SYNC_FRAME = "request-sync", PARAMETER_KEY_SUSPEND = "drop-input-frames",
        PARAMETER_KEY_VIDEO_BITRATE = "video-bitrate", PARAMETER_KEY_LOW_LATENCY = "low-latency",
        PARAMETER_KEY_TUNNEL_PEEK = "tunnel-peek", PARAMETER_KEY_HDR10_PLUS_INFO = "hdr10-plus-info",
        PARAMETER_KEY_OFFSET_TIME = "time-offset-us", PARAMETER_KEY_SUSPEND_TIME = "drop-start-time-us";

    public static final class BufferInfo {
        public int flags, offset, size;
        public long presentationTimeUs;
        public void set(int offset, int size, long timeUs, int flags) { this.offset = offset; this.size = size; this.presentationTimeUs = timeUs; this.flags = flags; }
    }
    public static final class CodecException extends IllegalStateException {
        public static final int ERROR_INSUFFICIENT_RESOURCE = 1100, ERROR_RECLAIMED = 1101;
        private final int code;
        public CodecException(String msg) { this(0, msg); }
        public CodecException(int code, String msg) { super(msg); this.code = code; }
        public boolean isTransient() { return false; }
        public boolean isRecoverable() { return false; }
        public int getErrorCode() { return code; }
        public String getDiagnosticInfo() { return "android.media.MediaCodec.error_" + Math.abs(code); }
    }
    public static final class CryptoException extends RuntimeException {
        public static final int ERROR_NO_KEY = 1, ERROR_KEY_EXPIRED = 2, ERROR_RESOURCE_BUSY = 3,
            ERROR_INSUFFICIENT_OUTPUT_PROTECTION = 4, ERROR_SESSION_NOT_OPENED = 5, ERROR_UNSUPPORTED_OPERATION = 6,
            ERROR_INSUFFICIENT_SECURITY = 7, ERROR_FRAME_TOO_LARGE = 8, ERROR_LOST_STATE = 9;
        private final int code;
        public CryptoException(int code, String msg) { super(msg); this.code = code; }
        public int getErrorCode() { return code; }
    }
    public static final class CryptoInfo {
        public static final class Pattern {
            private int enc, skip;
            public Pattern(int enc, int skip) { set(enc, skip); }
            public void set(int enc, int skip) { this.enc = enc; this.skip = skip; }
            public int getEncryptBlocks() { return enc; }
            public int getSkipBlocks() { return skip; }
        }
        public int numSubSamples, mode;
        public int[] numBytesOfClearData, numBytesOfEncryptedData;
        public byte[] key, iv;
        private Pattern pattern = new Pattern(0, 0);
        public void set(int n, int[] clear, int[] enc, byte[] key, byte[] iv, int mode) {
            numSubSamples = n; numBytesOfClearData = clear; numBytesOfEncryptedData = enc; this.key = key; this.iv = iv; this.mode = mode;
        }
        public void setPattern(Pattern p) { pattern = p == null ? new Pattern(0, 0) : p; }
        public Pattern getPattern() { return pattern; }
        @Override public String toString() {
            StringBuilder b = new StringBuilder();
            b.append(numSubSamples).append(" subsamples, mode ").append(mode);
            for (int i = 0; i < numSubSamples; i++) b.append(" [").append(numBytesOfClearData == null ? 0 : numBytesOfClearData[i]).append(',').append(numBytesOfEncryptedData == null ? 0 : numBytesOfEncryptedData[i]).append(']');
            return b.toString();
        }
    }
    public static abstract class Callback {
        public abstract void onInputBufferAvailable(MediaCodec codec, int index);
        public abstract void onOutputBufferAvailable(MediaCodec codec, int index, BufferInfo info);
        public abstract void onError(MediaCodec codec, CodecException e);
        public void onCryptoError(MediaCodec codec, CryptoException e) {}
        public abstract void onOutputFormatChanged(MediaCodec codec, MediaFormat format);
    }
    public interface OnFrameRenderedListener { void onFrameRendered(MediaCodec codec, long presentationTimeUs, long nanoTime); }
    public interface OnFirstTunnelFrameReadyListener { void onFirstTunnelFrameReady(MediaCodec codec); }

    // 画面の変換器への命令（media.js の DexMediaHost.call と同じ番号）
    static final int OP_CREATE = 1, OP_CONFIGURE = 2, OP_INPUT = 3, OP_PEEK = 4, OP_TAKE = 5, OP_RENDER = 6,
        OP_FLUSH = 7, OP_RELEASE = 8, OP_PENDING = 9, OP_SURFACE = 10;
    static int host(int op, int id, byte[] b, int off, int len, long a, int x) { return dexvm.Host.media(op, id, b, off, len, a, x); }
    static byte[] utf8(String s) { try { return s.getBytes("UTF-8"); } catch (Exception e) { return s.getBytes(); } }
    static int viewIdOf(Surface s) { return s == null || s.dexvmView == null ? 0 : dexvm.Host.viewId(s.dexvmView); }

    private final String name, mime;
    private final boolean video;
    private int id;              // 画面の変換器の番号（0 = まだ無い）
    private MediaFormat inFormat, outFormat;
    private Surface surface;
    private boolean started, released, eosQueued;
    private static final int NIN = 8, NOUT = 16;
    private final ByteBuffer[] inBufs = new ByteBuffer[NIN];
    private final boolean[] inFree = new boolean[NIN];
    private final ByteBuffer[] outBufs = new ByteBuffer[NOUT];
    private final int[] outTag = new int[NOUT];
    private final boolean[] outUsed = new boolean[NOUT];
    private final byte[] head = new byte[24];
    private Callback callback;
    private Handler callbackHandler;
    private OnFrameRenderedListener frameListener;
    private Handler frameHandler;
    private int scaling = VIDEO_SCALING_MODE_SCALE_TO_FIT;

    private MediaCodec(String name, String mime) {
        this.name = name; this.mime = mime; this.video = mime.startsWith("video/");
    }
    public static MediaCodec createByCodecName(String name) throws IOException {
        if (name == null) throw new NullPointerException("name");
        MediaCodecInfo info = MediaCodecList.byName(name);
        if (info == null || info.isEncoder()) throw new IllegalArgumentException("Failed to initialize " + name + ", error 0xfffffffe");
        return new MediaCodec(info.getName(), info.getSupportedTypes()[0]);
    }
    public static MediaCodec createDecoderByType(String type) throws IOException {
        MediaCodecInfo info = MediaCodecList.decoderFor(type);
        if (info == null) throw new IllegalArgumentException("No decoder for " + type);
        return new MediaCodec(info.getName(), type);
    }
    public static MediaCodec createEncoderByType(String type) throws IOException {
        throw new IOException("DexVM: encoder is not available (" + type + ")");
    }
    public static MediaCodec createPersistentInputSurface() { throw new UnsupportedOperationException(); }

    public String getName() { return name; }
    public String getCanonicalName() { return name; }
    public MediaCodecInfo getCodecInfo() { return MediaCodecList.byName(name); }

    public void configure(MediaFormat format, Surface surface, MediaCrypto crypto, int flags) {
        if ((flags & CONFIGURE_FLAG_ENCODE) != 0) throw new IllegalArgumentException("DexVM: encoder is not available");
        if (released) throw new IllegalStateException("released");
        if (format == null) format = new MediaFormat();
        inFormat = new MediaFormat(format);
        if (!inFormat.containsKey(MediaFormat.KEY_MIME)) inFormat.setString(MediaFormat.KEY_MIME, mime);
        this.surface = surface;
        if (id == 0) {
            byte[] m = utf8(mime);
            id = host(OP_CREATE, 0, m, 0, m.length, 0, 0);
            if (id <= 0) { id = 0; throw new CodecException(-12, "DexVM: this browser cannot decode " + mime); }
        }
        byte[] t = utf8(inFormat.dexvmText());
        if (host(OP_CONFIGURE, id, t, 0, t.length, 0, viewIdOf(surface)) < 0) throw new CodecException(-22, "DexVM: configure failed for " + mime);
        // 出力の形式（最初は入力どおり。変換が始まると画面から知らせが来る）
        outFormat = new MediaFormat();
        outFormat.setString(MediaFormat.KEY_MIME, video ? "video/raw" : "audio/raw");
        if (video) {
            outFormat.setInteger(MediaFormat.KEY_WIDTH, inFormat.getInteger(MediaFormat.KEY_WIDTH, 0));
            outFormat.setInteger(MediaFormat.KEY_HEIGHT, inFormat.getInteger(MediaFormat.KEY_HEIGHT, 0));
            outFormat.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface);
        } else {
            outFormat.setInteger(MediaFormat.KEY_SAMPLE_RATE, inFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE, 48000));
            outFormat.setInteger(MediaFormat.KEY_CHANNEL_COUNT, inFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT, 2));
            outFormat.setInteger(MediaFormat.KEY_PCM_ENCODING, AudioFormat.ENCODING_PCM_16BIT);
        }
        int size = inFormat.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 0);
        size = Math.max(size, video ? 2 * 1024 * 1024 : 128 * 1024);
        for (int i = 0; i < NIN; i++) { inBufs[i] = ByteBuffer.allocate(size).order(ByteOrder.nativeOrder()); inFree[i] = true; }
        resetOut();
    }
    public void configure(MediaFormat format, Surface surface, int flags, android.media.MediaDescrambler d) { configure(format, surface, (MediaCrypto) null, flags); }
    private void resetOut() { for (int i = 0; i < NOUT; i++) { outUsed[i] = false; outBufs[i] = null; } }

    public void start() {
        if (id == 0) throw new IllegalStateException("not configured");
        started = true;
        if (callback != null) pump();
    }
    public void stop() { started = false; if (id != 0) host(OP_FLUSH, id, null, 0, 0, 0, 0); }
    public void reset() {
        stop();
        if (id != 0) host(OP_RELEASE, id, null, 0, 0, 0, 0);
        id = 0; eosQueued = false;
    }
    public void release() {
        if (released) return;
        released = true; started = false;
        if (id != 0) host(OP_RELEASE, id, null, 0, 0, 0, 0);
        id = 0;
    }
    public void flush() {
        if (!started) throw new IllegalStateException("not started");
        host(OP_FLUSH, id, null, 0, 0, 0, 0);
        for (int i = 0; i < NIN; i++) { inFree[i] = true; if (inBufs[i] != null) inBufs[i].clear(); }
        resetOut();
        eosQueued = false;
        if (callback != null) pump();
    }

    // ---- 入力 ----
    public int dequeueInputBuffer(long timeoutUs) {
        check();
        if (eosQueued) return INFO_TRY_AGAIN_LATER;
        // 画面の変換器が詰まっていたら待ってもらう
        int pend = host(OP_PENDING, id, null, 0, 0, 0, 0);
        if (pend >= (video ? 6 : 24)) return INFO_TRY_AGAIN_LATER;
        for (int i = 0; i < NIN; i++) if (inFree[i]) { inFree[i] = false; inBufs[i].clear(); return i; }
        return INFO_TRY_AGAIN_LATER;
    }
    public ByteBuffer getInputBuffer(int i) {
        if (i < 0 || i >= NIN || inFree[i]) return null;
        return inBufs[i];
    }
    public ByteBuffer[] getInputBuffers() { return inBufs.clone(); }
    public void queueInputBuffer(int i, int offset, int size, long timeUs, int flags) {
        check();
        if (i < 0 || i >= NIN || inFree[i]) throw new IllegalStateException("bad input index " + i);
        ByteBuffer b = inBufs[i];
        byte[] data;
        int off;
        if (b.hasArray()) { data = b.array(); off = b.arrayOffset() + offset; }
        else { data = new byte[size]; ByteBuffer d = b.duplicate(); d.position(offset); d.get(data, 0, size); off = 0; }
        int r = host(OP_INPUT, id, data, off, size, timeUs, flags);
        inFree[i] = true;
        if ((flags & BUFFER_FLAG_END_OF_STREAM) != 0) eosQueued = true;
        if (r < 0) throw new CodecException(-1, "DexVM: decode failed (" + mime + ")");
        if (callback != null) pump();
    }
    public void queueSecureInputBuffer(int i, int offset, CryptoInfo info, long timeUs, int flags) {
        int size = 0;
        if (info != null) {
            for (int k = 0; k < info.numSubSamples; k++) {
                if (info.numBytesOfClearData != null) size += info.numBytesOfClearData[k];
                if (info.numBytesOfEncryptedData != null) size += info.numBytesOfEncryptedData[k];
            }
            if (info.mode != CRYPTO_MODE_UNENCRYPTED) throw new CryptoException(CryptoException.ERROR_UNSUPPORTED_OPERATION, "DexVM: encrypted media is not supported");
        }
        queueInputBuffer(i, offset, size, timeUs, flags);
    }

    // ---- 出力 ----
    public int dequeueOutputBuffer(BufferInfo info, long timeoutUs) {
        check();
        while (true) {
            if (host(OP_PEEK, id, head, 0, 24, 0, 0) < 0) return INFO_TRY_AGAIN_LATER;
            ByteBuffer h = ByteBuffer.wrap(head).order(ByteOrder.LITTLE_ENDIAN);
            int kind = h.getInt(0), size = h.getInt(4);
            long timeUs = (long) h.getDouble(8);
            int tag = h.getInt(16);
            if (kind == 0 || kind == 2) {
                int slot = -1;
                for (int k = 0; k < NOUT; k++) if (!outUsed[k]) { slot = k; break; }
                if (slot < 0) return INFO_TRY_AGAIN_LATER;   // 受け取ったまま返されていない入れ物が多すぎる
                byte[] d = new byte[size];
                host(OP_TAKE, id, d, 0, size, 0, 0);
                outUsed[slot] = true; outTag[slot] = tag;
                outBufs[slot] = ByteBuffer.wrap(d).order(ByteOrder.nativeOrder());
                if (kind == 2) info.set(0, 0, timeUs, BUFFER_FLAG_END_OF_STREAM);
                else info.set(0, size, timeUs, 0);
                return slot;
            }
            byte[] d = new byte[size];
            host(OP_TAKE, id, d, 0, size, 0, 0);
            String text;
            try { text = new String(d, "UTF-8"); } catch (Exception e) { text = new String(d); }
            if (kind == 1) {
                MediaFormat f = new MediaFormat(outFormat);
                for (String line : text.split("\n")) {
                    int e = line.indexOf('=');
                    if (e <= 0) continue;
                    try { f.setInteger(line.substring(0, e), Integer.parseInt(line.substring(e + 1).trim())); }
                    catch (NumberFormatException x) { f.setString(line.substring(0, e), line.substring(e + 1)); }
                }
                outFormat = f;
                return INFO_OUTPUT_FORMAT_CHANGED;
            }
            throw new CodecException(-1, "DexVM: " + text);
        }
    }
    public ByteBuffer getOutputBuffer(int i) {
        if (i < 0 || i >= NOUT || !outUsed[i]) return null;
        return outBufs[i];
    }
    public ByteBuffer[] getOutputBuffers() { return outBufs.clone(); }
    public android.media.Image getOutputImage(int i) { return null; }
    public android.media.Image getInputImage(int i) { return null; }
    public MediaFormat getOutputFormat() { return outFormat == null ? new MediaFormat() : new MediaFormat(outFormat); }
    public MediaFormat getOutputFormat(int i) { return getOutputFormat(); }
    public MediaFormat getInputFormat() { return inFormat == null ? new MediaFormat() : new MediaFormat(inFormat); }

    public void releaseOutputBuffer(int i, boolean render) { give(i, render, 0); }
    public void releaseOutputBuffer(int i, long renderTimestampNs) { give(i, true, renderTimestampNs); }
    private void give(int i, boolean render, long whenNs) {
        if (i < 0 || i >= NOUT || !outUsed[i]) throw new IllegalStateException("bad output index " + i);
        outUsed[i] = false; outBufs[i] = null;
        if (id == 0) return;
        if (video) {
            host(OP_RENDER, id, null, 0, 0, render ? 1 : 0, outTag[i]);
            if (render && frameListener != null) {
                final long t = System.nanoTime();
                final OnFrameRenderedListener l = frameListener;
                Runnable r = new Runnable() { public void run() { l.onFrameRendered(MediaCodec.this, 0, t); } };
                if (frameHandler != null) frameHandler.post(r); else r.run();
            }
        }
        if (callback != null) pump();
    }

    public void setOutputSurface(Surface s) {
        if (!video) throw new IllegalStateException("not a video codec");
        surface = s;
        if (id != 0) host(OP_SURFACE, id, null, 0, 0, 0, viewIdOf(s));
    }
    public void setVideoScalingMode(int mode) { scaling = mode; }
    public void setParameters(Bundle b) {}
    public PersistableBundle getMetrics() { return new PersistableBundle(); }
    public void setOnFrameRenderedListener(OnFrameRenderedListener l, Handler h) { frameListener = l; frameHandler = h; }
    public void setOnFirstTunnelFrameReadyListener(Handler h, OnFirstTunnelFrameReadyListener l) {}
    public Surface createInputSurface() { throw new IllegalStateException("not an encoder"); }
    public void setInputSurface(Surface s) { throw new IllegalStateException("not an encoder"); }
    public void signalEndOfInputStream() { throw new IllegalStateException("not an encoder"); }
    public void setAudioPresentation(Object p) {}
    public void subscribeToVendorParameters(java.util.List<String> names) {}
    public void unsubscribeFromVendorParameters(java.util.List<String> names) {}
    public java.util.List<String> getSupportedVendorParameters() { return new java.util.ArrayList<String>(); }

    // ---- 呼び返しのやりかた（setCallback） ----
    public void setCallback(Callback cb) { setCallback(cb, null); }
    public void setCallback(Callback cb, Handler h) {
        callback = cb;
        callbackHandler = h != null ? h : new Handler(android.os.Looper.getMainLooper());
    }
    private boolean pumping;
    private final ArrayDeque<Integer> cbFree = new ArrayDeque<>();
    /** 呼び返しのやりかたでは、空いた入れ物と出来たものを、時計で見に行って知らせる */
    private void pump() {
        if (pumping || callback == null) return;
        pumping = true;
        callbackHandler.postDelayed(new Runnable() { public void run() {
            pumping = false;
            if (!started || released || callback == null) return;
            try {
                while (true) {
                    BufferInfo info = new BufferInfo();
                    int o = dequeueOutputBuffer(info, 0);
                    if (o == INFO_OUTPUT_FORMAT_CHANGED) { callback.onOutputFormatChanged(MediaCodec.this, getOutputFormat()); continue; }
                    if (o < 0) break;
                    callback.onOutputBufferAvailable(MediaCodec.this, o, info);
                }
                int i;
                while ((i = dequeueInputBuffer(0)) >= 0) callback.onInputBufferAvailable(MediaCodec.this, i);
            } catch (CodecException e) { callback.onError(MediaCodec.this, e); return; }
            pump();
        } }, 5);
    }

    private void check() {
        if (released) throw new IllegalStateException("released");
        if (!started) throw new IllegalStateException("not started");
    }
}
