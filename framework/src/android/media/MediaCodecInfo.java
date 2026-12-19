package android.media;

import android.util.Range;
import java.util.ArrayList;
import java.util.List;

/** 変換器 1 つの情報 */
public final class MediaCodecInfo {
    private final String name, mime;
    private CodecCapabilities caps;
    MediaCodecInfo(String name, String mime) { this.name = name; this.mime = mime; }
    public String getName() { return name; }
    public String getCanonicalName() { return name; }
    public boolean isAlias() { return false; }
    public boolean isEncoder() { return false; }
    public boolean isVendor() { return true; }
    public boolean isSoftwareOnly() { return false; }
    public boolean isHardwareAccelerated() { return true; }
    public String[] getSupportedTypes() { return new String[] { mime }; }
    public CodecCapabilities getCapabilitiesForType(String type) {
        if (!mime.equalsIgnoreCase(type)) throw new IllegalArgumentException("codec does not support type " + type);
        if (caps == null) caps = new CodecCapabilities(mime);
        return caps;
    }
    public String toString() { return name; }

    public static final class CodecProfileLevel {
        public static final int AVCProfileBaseline = 1, AVCProfileMain = 2, AVCProfileExtended = 4, AVCProfileHigh = 8,
            AVCProfileHigh10 = 16, AVCProfileHigh422 = 32, AVCProfileHigh444 = 64, AVCProfileConstrainedBaseline = 0x10000,
            AVCProfileConstrainedHigh = 0x80000;
        public static final int AVCLevel1 = 1, AVCLevel1b = 2, AVCLevel11 = 4, AVCLevel12 = 8, AVCLevel13 = 16, AVCLevel2 = 32,
            AVCLevel21 = 64, AVCLevel22 = 128, AVCLevel3 = 256, AVCLevel31 = 512, AVCLevel32 = 1024, AVCLevel4 = 2048,
            AVCLevel41 = 4096, AVCLevel42 = 8192, AVCLevel5 = 16384, AVCLevel51 = 32768, AVCLevel52 = 65536,
            AVCLevel6 = 0x20000, AVCLevel61 = 0x40000, AVCLevel62 = 0x80000;
        public static final int HEVCProfileMain = 1, HEVCProfileMain10 = 2, HEVCProfileMainStill = 4,
            HEVCProfileMain10HDR10 = 0x1000, HEVCProfileMain10HDR10Plus = 0x2000;
        public static final int HEVCMainTierLevel1 = 1, HEVCHighTierLevel1 = 2, HEVCMainTierLevel2 = 4, HEVCHighTierLevel2 = 8,
            HEVCMainTierLevel21 = 16, HEVCHighTierLevel21 = 32, HEVCMainTierLevel3 = 64, HEVCHighTierLevel3 = 128,
            HEVCMainTierLevel31 = 256, HEVCHighTierLevel31 = 512, HEVCMainTierLevel4 = 1024, HEVCHighTierLevel4 = 2048,
            HEVCMainTierLevel41 = 4096, HEVCHighTierLevel41 = 8192, HEVCMainTierLevel5 = 16384, HEVCHighTierLevel5 = 32768,
            HEVCMainTierLevel51 = 65536, HEVCHighTierLevel51 = 0x20000, HEVCMainTierLevel52 = 0x40000, HEVCHighTierLevel52 = 0x80000,
            HEVCMainTierLevel6 = 0x100000, HEVCHighTierLevel6 = 0x200000, HEVCMainTierLevel61 = 0x400000, HEVCHighTierLevel61 = 0x800000,
            HEVCMainTierLevel62 = 0x1000000, HEVCHighTierLevel62 = 0x2000000;
        public static final int VP8ProfileMain = 1;
        public static final int VP8Level_Version0 = 1, VP8Level_Version1 = 2, VP8Level_Version2 = 4, VP8Level_Version3 = 8;
        public static final int VP9Profile0 = 1, VP9Profile1 = 2, VP9Profile2 = 4, VP9Profile3 = 8,
            VP9Profile2HDR = 0x1000, VP9Profile3HDR = 0x2000, VP9Profile2HDR10Plus = 0x4000, VP9Profile3HDR10Plus = 0x8000;
        public static final int VP9Level1 = 1, VP9Level11 = 2, VP9Level2 = 4, VP9Level21 = 8, VP9Level3 = 16, VP9Level31 = 32,
            VP9Level4 = 64, VP9Level41 = 128, VP9Level5 = 256, VP9Level51 = 512, VP9Level52 = 1024, VP9Level6 = 2048,
            VP9Level61 = 4096, VP9Level62 = 8192;
        public static final int AV1ProfileMain8 = 1, AV1ProfileMain10 = 2, AV1ProfileMain10HDR10 = 0x1000, AV1ProfileMain10HDR10Plus = 0x2000;
        public static final int AV1Level2 = 1, AV1Level21 = 2, AV1Level22 = 4, AV1Level23 = 8, AV1Level3 = 16, AV1Level31 = 32,
            AV1Level32 = 64, AV1Level33 = 128, AV1Level4 = 256, AV1Level41 = 512, AV1Level42 = 1024, AV1Level43 = 2048,
            AV1Level5 = 4096, AV1Level51 = 8192, AV1Level52 = 16384, AV1Level53 = 32768, AV1Level6 = 65536,
            AV1Level61 = 0x20000, AV1Level62 = 0x40000, AV1Level63 = 0x80000, AV1Level7 = 0x100000, AV1Level71 = 0x200000,
            AV1Level72 = 0x400000, AV1Level73 = 0x800000;
        public static final int AACObjectMain = 1, AACObjectLC = 2, AACObjectSSR = 3, AACObjectLTP = 4, AACObjectHE = 5,
            AACObjectScalable = 6, AACObjectERLC = 17, AACObjectERScalable = 20, AACObjectLD = 23, AACObjectHE_PS = 29,
            AACObjectELD = 39, AACObjectXHE = 42;
        public static final int MPEG4ProfileSimple = 1, MPEG4Level3 = 16, H263ProfileBaseline = 1, H263Level10 = 1;
        public static final int DolbyVisionProfileDvheStn = 0x20, DolbyVisionLevelUhd60 = 0x100;
        public int profile, level;
        public CodecProfileLevel() {}
        CodecProfileLevel(int p, int l) { profile = p; level = l; }
        public boolean equals(Object o) { return o instanceof CodecProfileLevel && ((CodecProfileLevel) o).profile == profile && ((CodecProfileLevel) o).level == level; }
        public int hashCode() { return profile * 31 + level; }
    }

    public static final class CodecCapabilities {
        public static final int COLOR_FormatYUV420Planar = 19, COLOR_FormatYUV420SemiPlanar = 21,
            COLOR_FormatYUV420Flexible = 0x7f420888, COLOR_FormatSurface = 0x7f000789, COLOR_Format32bitABGR8888 = 0x7f00a000,
            COLOR_FormatYUVP010 = 54, COLOR_QCOM_FormatYUV420SemiPlanar = 0x7fa30c00, COLOR_TI_FormatYUV420PackedSemiPlanar = 0x7f000100;
        public static final String FEATURE_AdaptivePlayback = "adaptive-playback", FEATURE_SecurePlayback = "secure-playback",
            FEATURE_TunneledPlayback = "tunneled-playback", FEATURE_PartialFrame = "partial-frame",
            FEATURE_FrameParsing = "frame-parsing", FEATURE_MultipleFrames = "multiple-frames",
            FEATURE_DynamicTimestamp = "dynamic-timestamp", FEATURE_LowLatency = "low-latency",
            FEATURE_IntraRefresh = "intra-refresh", FEATURE_QpBounds = "qp-bounds", FEATURE_EncodingStatistics = "encoding-statistics",
            FEATURE_HdrEditing = "hdr-editing", FEATURE_DynamicColorAspects = "dynamic-color-aspects";
        public CodecProfileLevel[] profileLevels;
        public int[] colorFormats;
        private final String mime;
        private VideoCapabilities video;
        private AudioCapabilities audio;
        CodecCapabilities(String mime) {
            this.mime = mime;
            ArrayList<CodecProfileLevel> p = new ArrayList<>();
            switch (mime) {
                case "video/avc":
                    for (int pr : new int[] { 1, 2, 4, 8, 0x10000, 0x80000 }) p.add(new CodecProfileLevel(pr, CodecProfileLevel.AVCLevel52));
                    break;
                case "video/hevc":
                    for (int pr : new int[] { 1, 2, 4, 0x1000, 0x2000 }) p.add(new CodecProfileLevel(pr, CodecProfileLevel.HEVCHighTierLevel62));
                    break;
                case "video/x-vnd.on2.vp9":
                    for (int pr : new int[] { 1, 4, 0x1000, 0x4000 }) p.add(new CodecProfileLevel(pr, CodecProfileLevel.VP9Level62));
                    break;
                case "video/x-vnd.on2.vp8":
                    p.add(new CodecProfileLevel(1, CodecProfileLevel.VP8Level_Version3));
                    break;
                case "video/av01":
                    for (int pr : new int[] { 1, 2, 0x1000, 0x2000 }) p.add(new CodecProfileLevel(pr, CodecProfileLevel.AV1Level73));
                    break;
                case "audio/mp4a-latm":
                    for (int pr : new int[] { 1, 2, 5, 29, 23, 39, 42 }) p.add(new CodecProfileLevel(pr, 0));
                    break;
            }
            profileLevels = p.toArray(new CodecProfileLevel[0]);
            colorFormats = mime.startsWith("video/") ? new int[] { COLOR_FormatSurface, COLOR_FormatYUV420Flexible } : new int[0];
            if (mime.startsWith("video/")) video = new VideoCapabilities(this);
            else audio = new AudioCapabilities(mime);
        }
        public String getMimeType() { return mime; }
        public boolean isFeatureSupported(String f) { return FEATURE_AdaptivePlayback.equals(f); }
        public boolean isFeatureRequired(String f) { return false; }
        public boolean isFormatSupported(MediaFormat f) {
            String m = f.getString(MediaFormat.KEY_MIME);
            if (m != null && !m.equalsIgnoreCase(mime)) return false;
            if (video != null) {
                int w = f.getInteger(MediaFormat.KEY_WIDTH, 0), h = f.getInteger(MediaFormat.KEY_HEIGHT, 0);
                return (w == 0 && h == 0) || video.isSizeSupported(w, h);
            }
            return true;
        }
        public int getMaxSupportedInstances() { return 16; }
        public MediaFormat getDefaultFormat() { MediaFormat f = new MediaFormat(); f.setString(MediaFormat.KEY_MIME, mime); return f; }
        public VideoCapabilities getVideoCapabilities() { return video; }
        public AudioCapabilities getAudioCapabilities() { return audio; }
        public EncoderCapabilities getEncoderCapabilities() { return null; }
        public static CodecCapabilities createFromProfileLevel(String mime, int profile, int level) {
            CodecCapabilities c = new CodecCapabilities(mime);
            c.profileLevels = new CodecProfileLevel[] { new CodecProfileLevel(profile, level) };
            return c;
        }
    }

    public static final class VideoCapabilities {
        static final int MAXW = 3840, MAXH = 2160;
        private final CodecCapabilities parent;
        VideoCapabilities(CodecCapabilities p) { parent = p; }
        public Range<Integer> getBitrateRange() { return Range.create(1, 200000000); }
        public Range<Integer> getSupportedWidths() { return Range.create(2, MAXW); }
        public Range<Integer> getSupportedHeights() { return Range.create(2, MAXW); }
        public int getWidthAlignment() { return 2; }
        public int getHeightAlignment() { return 2; }
        public Range<Integer> getSupportedFrameRates() { return Range.create(0, 240); }
        public Range<Integer> getSupportedWidthsFor(int h) {
            if (h < 2 || h > MAXW) throw new IllegalArgumentException("unsupported height");
            return Range.create(2, h > MAXH ? MAXH : MAXW);
        }
        public Range<Integer> getSupportedHeightsFor(int w) {
            if (w < 2 || w > MAXW) throw new IllegalArgumentException("unsupported width");
            return Range.create(2, w > MAXH ? MAXH : MAXW);
        }
        public Range<Double> getSupportedFrameRatesFor(int w, int h) {
            if (!isSizeSupported(w, h)) throw new IllegalArgumentException("unsupported size");
            // 大きい絵ほど 1 秒に出せる数は少ない（3840x2160 で 30 まで）
            double max = 30.0 * MAXW * MAXH / Math.max(1.0, (double) w * h);
            return Range.create(0.0, Math.min(240.0, max));
        }
        public Range<Double> getAchievableFrameRatesFor(int w, int h) { return null; }
        public boolean isSizeSupported(int w, int h) {
            if (w < 2 || h < 2 || (w & 1) != 0 || (h & 1) != 0) return w >= 1 && h >= 1 && w <= MAXW && h <= MAXW && (long) w * h <= (long) MAXW * MAXH;
            return Math.max(w, h) <= MAXW && Math.min(w, h) <= MAXH;
        }
        public boolean areSizeAndRateSupported(int w, int h, double fps) {
            return isSizeSupported(w, h) && fps <= getSupportedFrameRatesFor(w, h).getUpper();
        }
        public List<PerformancePoint> getSupportedPerformancePoints() {
            ArrayList<PerformancePoint> l = new ArrayList<>();
            l.add(new PerformancePoint(MAXW, MAXH, 30));
            l.add(new PerformancePoint(1920, 1080, 60));
            return l;
        }
        public static final class PerformancePoint {
            private final int w, h, rate;
            public PerformancePoint(int width, int height, int frameRate) { w = width; h = height; rate = frameRate; }
            public boolean covers(MediaFormat f) {
                int fw = f.getInteger(MediaFormat.KEY_WIDTH, 0), fh = f.getInteger(MediaFormat.KEY_HEIGHT, 0);
                Number fr = f.getNumber(MediaFormat.KEY_FRAME_RATE, 0);
                return covers(new PerformancePoint(fw, fh, (int) Math.ceil(fr.doubleValue())));
            }
            public boolean covers(PerformancePoint o) {
                long mine = (long) ((w + 15) / 16) * ((h + 15) / 16), other = (long) ((o.w + 15) / 16) * ((o.h + 15) / 16);
                return other <= mine && other * o.rate <= mine * rate;
            }
            public boolean equals(Object o) { return o instanceof PerformancePoint && ((PerformancePoint) o).w == w && ((PerformancePoint) o).h == h && ((PerformancePoint) o).rate == rate; }
            public int hashCode() { return (w * 31 + h) * 31 + rate; }
            public String toString() { return w + "x" + h + "@" + rate; }
        }
    }

    public static final class AudioCapabilities {
        private final String mime;
        AudioCapabilities(String m) { mime = m; }
        public Range<Integer> getBitrateRange() { return Range.create(8000, 960000); }
        public int[] getSupportedSampleRates() {
            return "audio/opus".equals(mime) ? new int[] { 8000, 12000, 16000, 24000, 48000 } : null;
        }
        @SuppressWarnings("unchecked")
        public Range<Integer>[] getSupportedSampleRateRanges() {
            int[] r = getSupportedSampleRates();
            if (r == null) return new Range[] { Range.create(7350, 192000) };
            Range<Integer>[] a = new Range[r.length];
            for (int i = 0; i < r.length; i++) a[i] = Range.create(r[i], r[i]);
            return a;
        }
        public boolean isSampleRateSupported(int rate) {
            for (Range<Integer> r : getSupportedSampleRateRanges()) if (r.contains(rate)) return true;
            return false;
        }
        public int getMaxInputChannelCount() { return 8; }
        public int getMinInputChannelCount() { return 1; }
        public Range<Integer>[] getInputChannelCountRanges() { @SuppressWarnings("unchecked") Range<Integer>[] a = new Range[] { Range.create(1, 8) }; return a; }
    }

    public static final class EncoderCapabilities {
        public static final int BITRATE_MODE_CQ = 0, BITRATE_MODE_VBR = 1, BITRATE_MODE_CBR = 2, BITRATE_MODE_CBR_FD = 3;
        public Range<Integer> getComplexityRange() { return Range.create(0, 0); }
        public Range<Integer> getQualityRange() { return Range.create(0, 0); }
        public boolean isBitrateModeSupported(int m) { return false; }
    }
}
