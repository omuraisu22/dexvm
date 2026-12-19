package android.os;
public abstract class VibrationEffect {
    public static final int DEFAULT_AMPLITUDE = -1, EFFECT_CLICK = 0, EFFECT_DOUBLE_CLICK = 1, EFFECT_TICK = 2, EFFECT_HEAVY_CLICK = 5;
    static final class Simple extends VibrationEffect {}
    public static VibrationEffect createOneShot(long ms, int a) { return new Simple(); }
    public static VibrationEffect createWaveform(long[] t, int r) { return new Simple(); }
    public static VibrationEffect createWaveform(long[] t, int[] a, int r) { return new Simple(); }
    public static VibrationEffect createPredefined(int id) { return new Simple(); }
}
