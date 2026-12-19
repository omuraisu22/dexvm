package android.media;

/** 音の大きさを時間で変える（DexVM では何もしない） */
public final class VolumeShaper implements AutoCloseable {
    VolumeShaper() {}
    public void apply(Operation o) {}
    public void replace(Configuration c, Operation o, boolean join) {}
    public float getVolume() { return 1f; }
    public void close() {}
    public static final class Configuration {
        public static final Configuration LINEAR_RAMP = new Configuration(), CUBIC_RAMP = new Configuration(),
            SINE_RAMP = new Configuration(), SCURVE_RAMP = new Configuration();
        public static final class Builder {
            public Builder() {}
            public Builder setCurve(float[] t, float[] v) { return this; }
            public Builder setDuration(long ms) { return this; }
            public Builder setInterpolatorType(int t) { return this; }
            public Configuration build() { return new Configuration(); }
        }
    }
    public static final class Operation {
        public static final Operation PLAY = new Operation(), REVERSE = new Operation();
    }
}
