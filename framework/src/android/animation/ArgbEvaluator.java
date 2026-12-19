package android.animation;

public class ArgbEvaluator implements TypeEvaluator {
    private static final ArgbEvaluator I = new ArgbEvaluator();
    public ArgbEvaluator() {}
    public static ArgbEvaluator getInstance() { return I; }
    public Object evaluate(float f, Object a, Object b) {
        int s = (Integer) a, e = (Integer) b;
        int sa = s >>> 24, sr = (s >> 16) & 255, sg = (s >> 8) & 255, sb = s & 255;
        int ea = e >>> 24, er = (e >> 16) & 255, eg = (e >> 8) & 255, eb = e & 255;
        return ((int) (sa + f * (ea - sa)) << 24) | ((int) (sr + f * (er - sr)) << 16) | ((int) (sg + f * (eg - sg)) << 8) | (int) (sb + f * (eb - sb));
    }
}
