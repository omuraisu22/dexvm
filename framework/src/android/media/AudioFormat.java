package android.media;

/** 音の形式（速さ・チャンネル・1 つ分の大きさ） */
public final class AudioFormat implements android.os.Parcelable {
    public static final int ENCODING_INVALID = 0, ENCODING_DEFAULT = 1, ENCODING_PCM_16BIT = 2, ENCODING_PCM_8BIT = 3,
        ENCODING_PCM_FLOAT = 4, ENCODING_AC3 = 5, ENCODING_E_AC3 = 6, ENCODING_DTS = 7, ENCODING_DTS_HD = 8, ENCODING_MP3 = 9,
        ENCODING_AAC_LC = 10, ENCODING_AAC_HE_V1 = 11, ENCODING_AAC_HE_V2 = 12, ENCODING_IEC61937 = 13, ENCODING_DOLBY_TRUEHD = 14,
        ENCODING_AAC_ELD = 15, ENCODING_AAC_XHE = 16, ENCODING_AC4 = 17, ENCODING_E_AC3_JOC = 18, ENCODING_DOLBY_MAT = 19,
        ENCODING_OPUS = 20, ENCODING_PCM_24BIT_PACKED = 21, ENCODING_PCM_32BIT = 22, ENCODING_MPEGH_BL_L3 = 23,
        ENCODING_MPEGH_BL_L4 = 24, ENCODING_MPEGH_LC_L3 = 25, ENCODING_MPEGH_LC_L4 = 26, ENCODING_DTS_UHD = 27, ENCODING_DRA = 28;
    public static final int SAMPLE_RATE_UNSPECIFIED = 0;
    public static final int CHANNEL_INVALID = 0, CHANNEL_OUT_DEFAULT = 1, CHANNEL_OUT_FRONT_LEFT = 4, CHANNEL_OUT_FRONT_RIGHT = 8,
        CHANNEL_OUT_FRONT_CENTER = 16, CHANNEL_OUT_LOW_FREQUENCY = 32, CHANNEL_OUT_BACK_LEFT = 64, CHANNEL_OUT_BACK_RIGHT = 128,
        CHANNEL_OUT_FRONT_LEFT_OF_CENTER = 256, CHANNEL_OUT_FRONT_RIGHT_OF_CENTER = 512, CHANNEL_OUT_BACK_CENTER = 1024,
        CHANNEL_OUT_SIDE_LEFT = 2048, CHANNEL_OUT_SIDE_RIGHT = 4096,
        CHANNEL_OUT_MONO = 4, CHANNEL_OUT_STEREO = 12, CHANNEL_OUT_QUAD = 204, CHANNEL_OUT_SURROUND = 1052,
        CHANNEL_OUT_5POINT1 = 252, CHANNEL_OUT_7POINT1 = 1020, CHANNEL_OUT_7POINT1_SURROUND = 6396,
        CHANNEL_OUT_5POINT1POINT2 = 0x3000fc, CHANNEL_OUT_5POINT1POINT4 = 0xb40fc, CHANNEL_OUT_7POINT1POINT2 = 0x31808fc,
        CHANNEL_OUT_7POINT1POINT4 = 0xb48fc;
    public static final int CHANNEL_IN_DEFAULT = 1, CHANNEL_IN_LEFT = 4, CHANNEL_IN_RIGHT = 8, CHANNEL_IN_FRONT = 16,
        CHANNEL_IN_MONO = 16, CHANNEL_IN_STEREO = 12;
    public static final int CHANNEL_CONFIGURATION_DEFAULT = 1, CHANNEL_CONFIGURATION_MONO = 2, CHANNEL_CONFIGURATION_STEREO = 3;

    int encoding = ENCODING_PCM_16BIT, rate = SAMPLE_RATE_UNSPECIFIED, mask = CHANNEL_INVALID, index = 0;
    public AudioFormat() {}
    public int getEncoding() { return encoding; }
    public int getSampleRate() { return rate; }
    public int getChannelMask() { return mask; }
    public int getChannelIndexMask() { return index; }
    public int getChannelCount() { return mask != 0 ? Integer.bitCount(channelOut(mask)) : Integer.bitCount(index); }
    public int getFrameSizeInBytes() { return getChannelCount() * bytesPer(encoding); }
    static int channelOut(int m) {
        if (m == CHANNEL_OUT_DEFAULT) return CHANNEL_OUT_STEREO;
        if (m == CHANNEL_CONFIGURATION_MONO) return CHANNEL_OUT_MONO;
        if (m == CHANNEL_CONFIGURATION_STEREO) return CHANNEL_OUT_STEREO;
        return m;
    }
    static int bytesPer(int enc) {
        switch (enc) {
            case ENCODING_PCM_8BIT: return 1;
            case ENCODING_PCM_FLOAT: case ENCODING_PCM_32BIT: return 4;
            case ENCODING_PCM_24BIT_PACKED: return 3;
            default: return 2;
        }
    }
    public boolean equals(Object o) {
        if (!(o instanceof AudioFormat)) return false;
        AudioFormat f = (AudioFormat) o;
        return f.encoding == encoding && f.rate == rate && f.mask == mask && f.index == index;
    }
    public int hashCode() { return ((encoding * 31 + rate) * 31 + mask) * 31 + index; }
    public String toString() { return "AudioFormat: enc=" + encoding + " rate=" + rate + " mask=0x" + Integer.toHexString(mask); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final Creator<AudioFormat> CREATOR = new Creator<AudioFormat>() {
        public AudioFormat createFromParcel(android.os.Parcel p) { return new AudioFormat(); }
        public AudioFormat[] newArray(int n) { return new AudioFormat[n]; }
    };
    public static final class Builder {
        private final AudioFormat f = new AudioFormat();
        public Builder() {}
        public Builder(AudioFormat o) { f.encoding = o.encoding; f.rate = o.rate; f.mask = o.mask; f.index = o.index; }
        public Builder setEncoding(int e) {
            if (e == ENCODING_DEFAULT) e = ENCODING_PCM_16BIT;
            f.encoding = e; return this;
        }
        public Builder setSampleRate(int r) {
            if ((r < 4000 || r > 192000) && r != SAMPLE_RATE_UNSPECIFIED) throw new IllegalArgumentException("Invalid sample rate " + r);
            f.rate = r; return this;
        }
        public Builder setChannelMask(int m) {
            if (m == CHANNEL_INVALID) throw new IllegalArgumentException("Invalid zero channel mask");
            f.mask = m; return this;
        }
        public Builder setChannelIndexMask(int m) { f.index = m; return this; }
        public AudioFormat build() { AudioFormat r = new AudioFormat(); r.encoding = f.encoding; r.rate = f.rate; r.mask = f.mask; r.index = f.index; return r; }
    }
}
