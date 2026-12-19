package android.media;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/**
 * 音を鳴らす。中身は画面の Web Audio（media.js の DexAudioTrack）。
 * 受け取れるのは 16 ビットの PCM（8 ビットと小数は 16 ビットに直して渡す）。
 */
public class AudioTrack implements AudioRouting, VolumeAutomation {
    public static final int PLAYSTATE_STOPPED = 1, PLAYSTATE_PAUSED = 2, PLAYSTATE_PLAYING = 3;
    public static final int MODE_STATIC = 0, MODE_STREAM = 1;
    public static final int STATE_UNINITIALIZED = 0, STATE_INITIALIZED = 1, STATE_NO_STATIC_DATA = 2;
    public static final int SUCCESS = 0, ERROR = -1, ERROR_BAD_VALUE = -2, ERROR_INVALID_OPERATION = -3, ERROR_DEAD_OBJECT = -6;
    public static final int WRITE_BLOCKING = 0, WRITE_NON_BLOCKING = 1;
    public static final int PERFORMANCE_MODE_NONE = 0, PERFORMANCE_MODE_LOW_LATENCY = 1, PERFORMANCE_MODE_POWER_SAVING = 2;
    public static final int ENCAPSULATION_MODE_NONE = 0, ENCAPSULATION_MODE_ELEMENTARY_STREAM = 1;
    public static final int DUAL_MONO_MODE_OFF = 0;

    public interface OnPlaybackPositionUpdateListener {
        void onMarkerReached(AudioTrack t);
        void onPeriodicNotification(AudioTrack t);
    }
    public interface OnRoutingChangedListener extends AudioRouting.OnRoutingChangedListener {
        void onRoutingChanged(AudioTrack t);
    }
    public static abstract class StreamEventCallback {
        public void onTearDown(AudioTrack t) {}
        public void onPresentationEnded(AudioTrack t) {}
        public void onDataRequest(AudioTrack t, int sizeInFrames) {}
    }

    private static final int OP_CREATE = 20, OP_WRITE = 21, OP_PLAY = 22, OP_PAUSE = 23, OP_FLUSH = 24, OP_RELEASE = 25,
        OP_POSITION = 26, OP_VOLUME = 27;
    private static int host(int op, int id, byte[] b, int off, int len, long a, int x) { return dexvm.Host.media(op, id, b, off, len, a, x); }

    private int id, state = STATE_UNINITIALIZED, playState = PLAYSTATE_STOPPED;
    private final int rate, mask, channels, encoding, mode, bufferBytes, session;
    private final AudioAttributes attrs;
    private PlaybackParams params = new PlaybackParams().allowDefaults();
    private long written;              // 渡したフレームの数
    private long headBase;             // flush の前までに鳴らした数（再生位置は flush で 0 に戻る）
    private boolean stopping;
    private byte[] tmp = new byte[0];

    public AudioTrack(int streamType, int sampleRate, int channelConfig, int audioFormat, int bufferSizeInBytes, int mode) {
        this(streamType, sampleRate, channelConfig, audioFormat, bufferSizeInBytes, mode, 0);
    }
    public AudioTrack(int streamType, int sampleRate, int channelConfig, int audioFormat, int bufferSizeInBytes, int mode, int sessionId) {
        this(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build(),
            new AudioFormat.Builder().setSampleRate(sampleRate).setChannelMask(channelConfig).setEncoding(audioFormat).build(),
            bufferSizeInBytes, mode, sessionId);
    }
    public AudioTrack(AudioAttributes attributes, AudioFormat format, int bufferSizeInBytes, int mode, int sessionId) {
        this.attrs = attributes;
        int r = format.getSampleRate();
        this.rate = r == 0 ? 48000 : r;
        this.mask = format.getChannelMask() == 0 ? AudioFormat.CHANNEL_OUT_STEREO : AudioFormat.channelOut(format.getChannelMask());
        this.channels = Math.max(1, Integer.bitCount(mask));
        this.encoding = format.getEncoding() == AudioFormat.ENCODING_DEFAULT ? AudioFormat.ENCODING_PCM_16BIT : format.getEncoding();
        this.mode = mode;
        this.bufferBytes = bufferSizeInBytes;
        this.session = sessionId == 0 ? 1 : sessionId;
        if (encoding != AudioFormat.ENCODING_PCM_16BIT && encoding != AudioFormat.ENCODING_PCM_8BIT && encoding != AudioFormat.ENCODING_PCM_FLOAT)
            throw new UnsupportedOperationException("DexVM: AudioTrack encoding " + encoding + " is not supported");
        if (bufferSizeInBytes <= 0) throw new IllegalArgumentException("Invalid audio buffer size " + bufferSizeInBytes);
        id = host(OP_CREATE, 0, null, 0, 0, rate, channels);
        state = id > 0 ? STATE_INITIALIZED : STATE_UNINITIALIZED;
    }

    public static int getMinBufferSize(int sampleRate, int channelConfig, int audioFormat) {
        int ch = Integer.bitCount(AudioFormat.channelOut(channelConfig));
        if (ch == 0 || sampleRate < 4000 || sampleRate > 192000) return ERROR_BAD_VALUE;
        if (audioFormat != AudioFormat.ENCODING_PCM_16BIT && audioFormat != AudioFormat.ENCODING_PCM_8BIT
            && audioFormat != AudioFormat.ENCODING_PCM_FLOAT && audioFormat != AudioFormat.ENCODING_DEFAULT) return ERROR_BAD_VALUE;
        // 約 40ms 分
        return sampleRate / 25 * ch * AudioFormat.bytesPer(audioFormat);
    }
    public static boolean isDirectPlaybackSupported(AudioFormat f, AudioAttributes a) { return false; }
    public static boolean isOffloadedPlaybackSupported(AudioFormat f, AudioAttributes a) { return false; }
    public static int getNativeOutputSampleRate(int streamType) { return 48000; }
    public static float getMinVolume() { return 0f; }
    public static float getMaxVolume() { return 1f; }

    public int getState() { return state; }
    public int getPlayState() { return playState; }
    public int getSampleRate() { return rate; }
    public int getPlaybackRate() { return rate; }
    public int setPlaybackRate(int r) { return SUCCESS; }
    public int getChannelConfiguration() { return mask; }
    public int getChannelCount() { return channels; }
    public int getAudioFormat() { return encoding; }
    public AudioFormat getFormat() { return new AudioFormat.Builder().setSampleRate(rate).setChannelMask(mask).setEncoding(encoding).build(); }
    public int getAudioSessionId() { return session; }
    public int getStreamType() { return AudioManager.STREAM_MUSIC; }
    public AudioAttributes getAudioAttributes() { return attrs; }
    public int getBufferSizeInFrames() { return bufferBytes / (channels * AudioFormat.bytesPer(encoding)); }
    public int getBufferCapacityInFrames() { return getBufferSizeInFrames(); }
    public int setBufferSizeInFrames(int n) { return getBufferSizeInFrames(); }
    public int getUnderrunCount() { return 0; }
    public int getPerformanceMode() { return PERFORMANCE_MODE_NONE; }
    public boolean isOffloadedPlayback() { return false; }
    public int getNotificationMarkerPosition() { return 0; }
    public int getPositionNotificationPeriod() { return 0; }
    public int setNotificationMarkerPosition(int m) { return SUCCESS; }
    public int setPositionNotificationPeriod(int p) { return SUCCESS; }
    public void setPlaybackPositionUpdateListener(OnPlaybackPositionUpdateListener l) {}
    public void setPlaybackPositionUpdateListener(OnPlaybackPositionUpdateListener l, android.os.Handler h) {}
    public void setPlaybackParams(PlaybackParams p) { if (p == null) throw new IllegalArgumentException(); params = p; }
    public PlaybackParams getPlaybackParams() { return params; }
    public void setOffloadDelayPadding(int delay, int padding) {}
    public void setOffloadEndOfStream() {}
    public void registerStreamEventCallback(java.util.concurrent.Executor e, StreamEventCallback cb) {}
    public void unregisterStreamEventCallback(StreamEventCallback cb) {}
    public int attachAuxEffect(int effectId) { return SUCCESS; }
    public int setAuxEffectSendLevel(float l) { return SUCCESS; }
    public int setPresentation(Object p) { return SUCCESS; }
    public int setDualMonoMode(int m) { return SUCCESS; }
    public int getDualMonoMode() { return DUAL_MONO_MODE_OFF; }
    public boolean setPreferredDevice(AudioDeviceInfo d) { return true; }
    public AudioDeviceInfo getPreferredDevice() { return null; }
    public AudioDeviceInfo getRoutedDevice() { return null; }
    public void addOnRoutingChangedListener(AudioRouting.OnRoutingChangedListener l, android.os.Handler h) {}
    public void removeOnRoutingChangedListener(AudioRouting.OnRoutingChangedListener l) {}
    public void addOnRoutingChangedListener(OnRoutingChangedListener l, android.os.Handler h) {}
    public void removeOnRoutingChangedListener(OnRoutingChangedListener l) {}
    public VolumeShaper createVolumeShaper(VolumeShaper.Configuration c) { return new VolumeShaper(); }

    public int setVolume(float v) { if (id > 0) host(OP_VOLUME, id, null, 0, 0, (long) (Math.max(0f, Math.min(1f, v)) * 1000), 0); return SUCCESS; }
    public int setStereoVolume(float l, float r) { return setVolume(Math.max(l, r)); }

    public void play() {
        if (state != STATE_INITIALIZED) throw new IllegalStateException("play() called on uninitialized AudioTrack.");
        playState = PLAYSTATE_PLAYING; stopping = false;
        host(OP_PLAY, id, null, 0, 0, 0, 0);
    }
    public void pause() {
        if (state != STATE_INITIALIZED) throw new IllegalStateException("pause() called on uninitialized AudioTrack.");
        if (playState == PLAYSTATE_PLAYING) playState = PLAYSTATE_PAUSED;
        host(OP_PAUSE, id, null, 0, 0, 0, 0);
    }
    /** 止める: 渡した分は最後まで鳴らす（本物と同じ） */
    public void stop() {
        if (state != STATE_INITIALIZED) throw new IllegalStateException("stop() called on uninitialized AudioTrack.");
        playState = PLAYSTATE_STOPPED; stopping = true;
    }
    public void flush() {
        if (state != STATE_INITIALIZED || playState == PLAYSTATE_PLAYING) return;
        host(OP_FLUSH, id, null, 0, 0, 0, 0);
        written = 0; headBase = 0; stopping = false;
    }
    public void release() {
        if (id > 0) host(OP_RELEASE, id, null, 0, 0, 0, 0);
        id = 0; state = STATE_UNINITIALIZED; playState = PLAYSTATE_STOPPED;
    }

    public int getPlaybackHeadPosition() {
        if (id <= 0) return 0;
        long p = headBase + (host(OP_POSITION, id, null, 0, 0, 0, 0) & 0xffffffffL);
        return (int) p;
    }
    public boolean getTimestamp(AudioTimestamp ts) {
        if (id <= 0 || playState != PLAYSTATE_PLAYING) return false;
        ts.framePosition = getPlaybackHeadPosition() & 0xffffffffL;
        ts.nanoTime = System.nanoTime();
        return true;
    }
    public int getLatency() { return 40; }

    // ---- 書く ----
    public int write(byte[] data, int off, int size) { return write(data, off, size, WRITE_BLOCKING); }
    public int write(byte[] data, int off, int size, int mode) {
        if (state != STATE_INITIALIZED) return ERROR_INVALID_OPERATION;
        if (data == null || off < 0 || size < 0 || off + size > data.length) return ERROR_BAD_VALUE;
        return push(data, off, size, encoding);
    }
    public int write(short[] data, int off, int size) { return write(data, off, size, WRITE_BLOCKING); }
    public int write(short[] data, int off, int size, int mode) {
        if (state != STATE_INITIALIZED) return ERROR_INVALID_OPERATION;
        byte[] b = bytes(size * 2);
        for (int i = 0; i < size; i++) { short s = data[off + i]; b[i * 2] = (byte) s; b[i * 2 + 1] = (byte) (s >> 8); }
        int n = push(b, 0, size * 2, AudioFormat.ENCODING_PCM_16BIT);
        return n < 0 ? n : n / 2;
    }
    public int write(float[] data, int off, int size, int mode) {
        if (state != STATE_INITIALIZED) return ERROR_INVALID_OPERATION;
        byte[] b = bytes(size * 2);
        for (int i = 0; i < size; i++) { short s = f2s(data[off + i]); b[i * 2] = (byte) s; b[i * 2 + 1] = (byte) (s >> 8); }
        int n = push(b, 0, size * 2, AudioFormat.ENCODING_PCM_16BIT);
        return n < 0 ? n : n / 2;
    }
    public int write(ByteBuffer buf, int size, int mode) {
        if (state != STATE_INITIALIZED) return ERROR_INVALID_OPERATION;
        if (buf == null || size < 0 || size > buf.remaining()) return ERROR_BAD_VALUE;
        int n;
        if (buf.hasArray()) n = push(buf.array(), buf.arrayOffset() + buf.position(), size, encoding);
        else { byte[] b = new byte[size]; buf.duplicate().get(b); n = push(b, 0, size, encoding); }
        if (n > 0) buf.position(buf.position() + n);
        return n;
    }
    public int write(ByteBuffer buf, int size, int mode, long timestamp) { return write(buf, size, mode); }

    private byte[] bytes(int n) { if (tmp.length < n) tmp = new byte[n]; return tmp; }
    private static short f2s(float f) { float v = f * 32767f; if (v > 32767f) v = 32767f; if (v < -32768f) v = -32768f; return (short) v; }
    /** 画面へ渡す。返すのは受け取った元の大きさ（バイト） */
    private int push(byte[] data, int off, int size, int enc) {
        int bpf = channels * AudioFormat.bytesPer(enc);
        int frames = size / bpf;
        if (frames <= 0) return 0;
        int got;
        if (enc == AudioFormat.ENCODING_PCM_16BIT) {
            got = host(OP_WRITE, id, data, off, frames * bpf, 0, 0);
            if (got < 0) return ERROR;
            got /= bpf;
        } else {
            byte[] b = new byte[frames * channels * 2];
            ByteBuffer src = ByteBuffer.wrap(data, off, frames * bpf).order(ByteOrder.nativeOrder());
            for (int i = 0; i < frames * channels; i++) {
                short s = enc == AudioFormat.ENCODING_PCM_8BIT ? (short) (((data[off + i] & 0xff) - 128) << 8) : f2s(src.getFloat(off + i * 4));
                b[i * 2] = (byte) s; b[i * 2 + 1] = (byte) (s >> 8);
            }
            got = host(OP_WRITE, id, b, 0, b.length, 0, 0);
            if (got < 0) return ERROR;
            got /= channels * 2;
        }
        written += got;
        return got * bpf;
    }
    public static class Builder {
        private AudioAttributes attrs = new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build();
        private AudioFormat format;
        private int size = 0, mode = MODE_STREAM, session = 0;
        public Builder() {}
        public Builder setAudioAttributes(AudioAttributes a) { attrs = a; return this; }
        public Builder setAudioFormat(AudioFormat f) { format = f; return this; }
        public Builder setBufferSizeInBytes(int n) { size = n; return this; }
        public Builder setTransferMode(int m) { mode = m; return this; }
        public Builder setSessionId(int s) { session = s; return this; }
        public Builder setPerformanceMode(int m) { return this; }
        public Builder setOffloadedPlayback(boolean o) { return this; }
        public Builder setEncapsulationMode(int m) { return this; }
        public Builder setTunerConfiguration(Object c) { return this; }
        public AudioTrack build() {
            AudioFormat f = format != null ? format : new AudioFormat.Builder().setSampleRate(48000).setChannelMask(AudioFormat.CHANNEL_OUT_STEREO).setEncoding(AudioFormat.ENCODING_PCM_16BIT).build();
            int n = size > 0 ? size : getMinBufferSize(f.getSampleRate() == 0 ? 48000 : f.getSampleRate(), f.getChannelMask() == 0 ? AudioFormat.CHANNEL_OUT_STEREO : f.getChannelMask(), f.getEncoding());
            return new AudioTrack(attrs, f, n, mode, session);
        }
    }
}
