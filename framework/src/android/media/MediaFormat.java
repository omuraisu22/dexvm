package android.media;

import java.nio.ByteBuffer;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/** 音や動画の形式（名前 → 値） */
public final class MediaFormat {
    public static final String MIMETYPE_VIDEO_VP8 = "video/x-vnd.on2.vp8", MIMETYPE_VIDEO_VP9 = "video/x-vnd.on2.vp9",
        MIMETYPE_VIDEO_AV1 = "video/av01", MIMETYPE_VIDEO_AVC = "video/avc", MIMETYPE_VIDEO_HEVC = "video/hevc",
        MIMETYPE_VIDEO_MPEG4 = "video/mp4v-es", MIMETYPE_VIDEO_H263 = "video/3gpp", MIMETYPE_VIDEO_MPEG2 = "video/mpeg2",
        MIMETYPE_VIDEO_RAW = "video/raw", MIMETYPE_VIDEO_DOLBY_VISION = "video/dolby-vision", MIMETYPE_VIDEO_SCRAMBLED = "video/scrambled",
        MIMETYPE_AUDIO_AMR_NB = "audio/3gpp", MIMETYPE_AUDIO_AMR_WB = "audio/amr-wb", MIMETYPE_AUDIO_MPEG = "audio/mpeg",
        MIMETYPE_AUDIO_AAC = "audio/mp4a-latm", MIMETYPE_AUDIO_QCELP = "audio/qcelp", MIMETYPE_AUDIO_VORBIS = "audio/vorbis",
        MIMETYPE_AUDIO_OPUS = "audio/opus", MIMETYPE_AUDIO_G711_ALAW = "audio/g711-alaw", MIMETYPE_AUDIO_G711_MLAW = "audio/g711-mlaw",
        MIMETYPE_AUDIO_RAW = "audio/raw", MIMETYPE_AUDIO_FLAC = "audio/flac", MIMETYPE_AUDIO_MSGSM = "audio/gsm",
        MIMETYPE_AUDIO_AC3 = "audio/ac3", MIMETYPE_AUDIO_EAC3 = "audio/eac3", MIMETYPE_AUDIO_SCRAMBLED = "audio/scrambled",
        MIMETYPE_TEXT_VTT = "text/vtt", MIMETYPE_TEXT_SUBRIP = "application/x-subrip", MIMETYPE_TEXT_CEA_608 = "text/cea-608";
    public static final String KEY_MIME = "mime", KEY_LANGUAGE = "language", KEY_SAMPLE_RATE = "sample-rate",
        KEY_CHANNEL_COUNT = "channel-count", KEY_WIDTH = "width", KEY_HEIGHT = "height", KEY_MAX_WIDTH = "max-width",
        KEY_MAX_HEIGHT = "max-height", KEY_MAX_INPUT_SIZE = "max-input-size", KEY_BIT_RATE = "bitrate",
        KEY_COLOR_FORMAT = "color-format", KEY_FRAME_RATE = "frame-rate", KEY_I_FRAME_INTERVAL = "i-frame-interval",
        KEY_DURATION = "durationUs", KEY_IS_ADTS = "is-adts", KEY_CHANNEL_MASK = "channel-mask", KEY_AAC_PROFILE = "aac-profile",
        KEY_PROFILE = "profile", KEY_LEVEL = "level", KEY_PRIORITY = "priority", KEY_OPERATING_RATE = "operating-rate",
        KEY_ROTATION = "rotation-degrees", KEY_PCM_ENCODING = "pcm-encoding", KEY_AUDIO_SESSION_ID = "audio-session-id",
        KEY_COLOR_STANDARD = "color-standard", KEY_COLOR_TRANSFER = "color-transfer", KEY_COLOR_RANGE = "color-range",
        KEY_HDR_STATIC_INFO = "hdr-static-info", KEY_HDR10_PLUS_INFO = "hdr10-plus-info", KEY_TRACK_ID = "track-id",
        KEY_LOW_LATENCY = "low-latency", KEY_ENCODER_DELAY = "encoder-delay", KEY_ENCODER_PADDING = "encoder-padding",
        KEY_STRIDE = "stride", KEY_SLICE_HEIGHT = "slice-height", KEY_CROP_LEFT = "crop-left", KEY_CROP_RIGHT = "crop-right",
        KEY_CROP_TOP = "crop-top", KEY_CROP_BOTTOM = "crop-bottom", KEY_IS_DEFAULT = "is-default",
        KEY_IS_AUTOSELECT = "is-autoselect", KEY_IS_FORCED_SUBTITLE = "is-forced-subtitle", KEY_PIXEL_ASPECT_RATIO_WIDTH = "sar-width",
        KEY_PIXEL_ASPECT_RATIO_HEIGHT = "sar-height", KEY_MAX_B_FRAMES = "max-bframes", KEY_LATENCY = "latency",
        KEY_FEATURE_ = "feature-", KEY_CAPTURE_RATE = "capture-rate", KEY_REPEAT_PREVIOUS_FRAME_AFTER = "repeat-previous-frame-after",
        KEY_PUSH_BLANK_BUFFERS_ON_STOP = "push-blank-buffers-on-shutdown", KEY_MAX_FPS_TO_ENCODER = "max-fps-to-encoder",
        KEY_ALLOW_FRAME_DROP = "allow-frame-drop", KEY_QUALITY = "quality", KEY_COMPLEXITY = "complexity",
        KEY_BITRATE_MODE = "bitrate-mode", KEY_FLAC_COMPRESSION_LEVEL = "flac-compression-level",
        KEY_AAC_SBR_MODE = "aac-sbr-mode", KEY_AAC_DRC_TARGET_REFERENCE_LEVEL = "aac-target-ref-level",
        KEY_TEMPORAL_LAYERING = "ts-schema", KEY_PREPEND_HEADER_TO_SYNC_FRAMES = "prepend-sps-pps-to-idr-frames",
        KEY_CODECS_STRING = "codecs-string";
    public static final String FEATURE_AdaptivePlayback = "adaptive-playback", FEATURE_SecurePlayback = "secure-playback",
        FEATURE_TunneledPlayback = "tunneled-playback", FEATURE_PartialFrame = "partial-frame", FEATURE_LowLatency = "low-latency";
    public static final int COLOR_STANDARD_BT709 = 1, COLOR_STANDARD_BT601_PAL = 2, COLOR_STANDARD_BT601_NTSC = 4, COLOR_STANDARD_BT2020 = 6;
    public static final int COLOR_TRANSFER_LINEAR = 1, COLOR_TRANSFER_SDR_VIDEO = 3, COLOR_TRANSFER_ST2084 = 6, COLOR_TRANSFER_HLG = 7;
    public static final int COLOR_RANGE_FULL = 1, COLOR_RANGE_LIMITED = 2;
    public static final int TYPE_NULL = 0, TYPE_INTEGER = 1, TYPE_LONG = 2, TYPE_FLOAT = 3, TYPE_STRING = 4, TYPE_BYTE_BUFFER = 5;

    final Map<String, Object> map = new HashMap<>();

    public MediaFormat() {}
    public MediaFormat(MediaFormat other) { map.putAll(other.map); }
    public static MediaFormat createAudioFormat(String mime, int rate, int channels) {
        MediaFormat f = new MediaFormat(); f.setString(KEY_MIME, mime); f.setInteger(KEY_SAMPLE_RATE, rate); f.setInteger(KEY_CHANNEL_COUNT, channels); return f;
    }
    public static MediaFormat createVideoFormat(String mime, int w, int h) {
        MediaFormat f = new MediaFormat(); f.setString(KEY_MIME, mime); f.setInteger(KEY_WIDTH, w); f.setInteger(KEY_HEIGHT, h); return f;
    }
    public static MediaFormat createSubtitleFormat(String mime, String lang) {
        MediaFormat f = new MediaFormat(); f.setString(KEY_MIME, mime); f.setString(KEY_LANGUAGE, lang); return f;
    }
    public boolean containsKey(String k) { return map.containsKey(k); }
    public boolean containsFeature(String f) { return map.containsKey(KEY_FEATURE_ + f); }
    public int getValueTypeForKey(String k) {
        Object v = map.get(k);
        if (v == null) return TYPE_NULL;
        if (v instanceof Integer) return TYPE_INTEGER; if (v instanceof Long) return TYPE_LONG;
        if (v instanceof Float) return TYPE_FLOAT; if (v instanceof String) return TYPE_STRING; return TYPE_BYTE_BUFFER;
    }
    private Object need(String k) { Object v = map.get(k); if (v == null) throw new NullPointerException("no key: " + k); return v; }
    public int getInteger(String k) { return ((Number) need(k)).intValue(); }
    public int getInteger(String k, int d) { Object v = map.get(k); return v instanceof Number ? ((Number) v).intValue() : d; }
    public long getLong(String k) { return ((Number) need(k)).longValue(); }
    public long getLong(String k, long d) { Object v = map.get(k); return v instanceof Number ? ((Number) v).longValue() : d; }
    public float getFloat(String k) { return ((Number) need(k)).floatValue(); }
    public float getFloat(String k, float d) { Object v = map.get(k); return v instanceof Number ? ((Number) v).floatValue() : d; }
    public String getString(String k) { Object v = map.get(k); return v == null ? null : v.toString(); }
    public String getString(String k, String d) { String v = getString(k); return v == null ? d : v; }
    public Number getNumber(String k) { return (Number) map.get(k); }
    public Number getNumber(String k, Number d) { Object v = map.get(k); return v instanceof Number ? (Number) v : d; }
    public ByteBuffer getByteBuffer(String k) { return (ByteBuffer) map.get(k); }
    public ByteBuffer getByteBuffer(String k, ByteBuffer d) { Object v = map.get(k); return v instanceof ByteBuffer ? (ByteBuffer) v : d; }
    public boolean getFeatureEnabled(String f) {
        Object v = map.get(KEY_FEATURE_ + f);
        if (v == null) throw new IllegalArgumentException("feature is not specified");
        return ((Number) v).intValue() != 0;
    }
    public void setInteger(String k, int v) { map.put(k, Integer.valueOf(v)); }
    public void setLong(String k, long v) { map.put(k, Long.valueOf(v)); }
    public void setFloat(String k, float v) { map.put(k, Float.valueOf(v)); }
    public void setString(String k, String v) { map.put(k, v); }
    public void setByteBuffer(String k, ByteBuffer v) { map.put(k, v); }
    public void setFeatureEnabled(String f, boolean on) { setInteger(KEY_FEATURE_ + f, on ? 1 : 0); }
    public void removeKey(String k) { map.remove(k); }
    public void removeFeature(String f) { map.remove(KEY_FEATURE_ + f); }
    public Set<String> getKeys() {
        HashSet<String> s = new HashSet<>();
        for (String k : map.keySet()) if (!k.startsWith(KEY_FEATURE_)) s.add(k);
        return s;
    }
    public Set<String> getFeatures() {
        HashSet<String> s = new HashSet<>();
        for (String k : map.keySet()) if (k.startsWith(KEY_FEATURE_)) s.add(k.substring(KEY_FEATURE_.length()));
        return s;
    }
    /** 画面の変換器へ渡す文字（1 行に「名前=値」。ByteBuffer は 16 進） */
    String dexvmText() {
        StringBuilder b = new StringBuilder();
        for (Map.Entry<String, Object> e : map.entrySet()) {
            Object v = e.getValue();
            b.append(e.getKey()).append('=');
            if (v instanceof ByteBuffer) {
                ByteBuffer bb = ((ByteBuffer) v).duplicate();
                bb.position(0);
                final String H = "0123456789abcdef";
                while (bb.hasRemaining()) { int x = bb.get() & 0xff; b.append(H.charAt(x >> 4)).append(H.charAt(x & 15)); }
            } else b.append(v);
            b.append('\n');
        }
        return b.toString();
    }
    public String toString() { return map.toString(); }
}
