package android.media;

/** 使える変換器の一覧（画面の WebCodecs で変換できるもの） */
public final class MediaCodecList {
    public static final int REGULAR_CODECS = 0, ALL_CODECS = 1;
    private static MediaCodecInfo[] all;
    static synchronized MediaCodecInfo[] all() {
        if (all == null) {
            MediaCodecInfo[] cand = new MediaCodecInfo[] {
                new MediaCodecInfo("c2.dexvm.avc.decoder", "video/avc"),
                new MediaCodecInfo("c2.dexvm.hevc.decoder", "video/hevc"),
                new MediaCodecInfo("c2.dexvm.vp9.decoder", "video/x-vnd.on2.vp9"),
                new MediaCodecInfo("c2.dexvm.vp8.decoder", "video/x-vnd.on2.vp8"),
                new MediaCodecInfo("c2.dexvm.av1.decoder", "video/av01"),
                new MediaCodecInfo("c2.dexvm.aac.decoder", "audio/mp4a-latm"),
                new MediaCodecInfo("c2.dexvm.opus.decoder", "audio/opus"),
                new MediaCodecInfo("c2.dexvm.mp3.decoder", "audio/mpeg"),
                new MediaCodecInfo("c2.dexvm.flac.decoder", "audio/flac"),
                new MediaCodecInfo("c2.dexvm.vorbis.decoder", "audio/vorbis"),
            };
            // 画面（ブラウザ）が変換できるものだけ並べる
            java.util.ArrayList<MediaCodecInfo> ok = new java.util.ArrayList<>();
            for (MediaCodecInfo i : cand) {
                byte[] m = MediaCodec.utf8(i.getSupportedTypes()[0]);
                if (MediaCodec.host(11, 0, m, 0, m.length, 0, 0) > 0) ok.add(i);
            }
            all = ok.toArray(new MediaCodecInfo[0]);
        }
        return all;
    }
    static MediaCodecInfo byName(String name) {
        for (MediaCodecInfo i : all()) if (i.getName().equals(name)) return i;
        return null;
    }
    static MediaCodecInfo decoderFor(String mime) {
        for (MediaCodecInfo i : all()) if (i.getSupportedTypes()[0].equalsIgnoreCase(mime)) return i;
        return null;
    }
    private final int kind;
    public MediaCodecList(int kind) { this.kind = kind; }
    public MediaCodecInfo[] getCodecInfos() { return all().clone(); }
    public static int getCodecCount() { return all().length; }
    public static MediaCodecInfo getCodecInfoAt(int i) {
        if (i < 0 || i >= all().length) throw new IllegalArgumentException();
        return all()[i];
    }
    public String findDecoderForFormat(MediaFormat f) {
        String mime = f.getString(MediaFormat.KEY_MIME);
        MediaCodecInfo i = mime == null ? null : decoderFor(mime);
        return i == null ? null : i.getName();
    }
    public String findEncoderForFormat(MediaFormat f) { return null; }
}
