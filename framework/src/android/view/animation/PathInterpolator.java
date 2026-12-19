package android.view.animation;

public class PathInterpolator extends BaseInterpolator {
    private final float x1, y1, x2, y2;
    public PathInterpolator(float cx, float cy) { this(cx, cy, cx, cy); }
    public PathInterpolator(float a, float b, float c, float d) { x1 = a; y1 = b; x2 = c; y2 = d; }
    public PathInterpolator(android.graphics.Path p) { this(0.4f, 0f, 0.2f, 1f); }
    /** 3 次ベジェ（0,0)-(x1,y1)-(x2,y2)-(1,1) で、x = t の y を探す */
    public float getInterpolation(float t) {
        if (t <= 0) return 0; if (t >= 1) return 1;
        float lo = 0, hi = 1, u = t;
        for (int i = 0; i < 20; i++) { u = (lo + hi) / 2; float x = bez(u, x1, x2); if (x < t) lo = u; else hi = u; }
        return bez(u, y1, y2);
    }
    private static float bez(float u, float a, float b) { float v = 1 - u; return 3 * v * v * u * a + 3 * v * u * u * b + u * u * u; }
}
