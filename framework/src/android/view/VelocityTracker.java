package android.view;
/** 指の速さ。最後の数点から求める */
public final class VelocityTracker {
    private final float[] xs = new float[20], ys = new float[20]; private final long[] ts = new long[20];
    private int n; private float vx, vy;
    public static VelocityTracker obtain() { return new VelocityTracker(); }
    public void recycle() {}
    public void clear() { n = 0; vx = vy = 0; }
    public void addMovement(MotionEvent e) {
        if (e.getActionMasked() == MotionEvent.ACTION_DOWN) n = 0;
        int i = n % 20; xs[i] = e.getRawX(); ys[i] = e.getRawY(); ts[i] = e.getEventTime(); n++;
    }
    public void computeCurrentVelocity(int units) { computeCurrentVelocity(units, Float.MAX_VALUE); }
    public void computeCurrentVelocity(int units, float max) {
        if (n < 2) { vx = vy = 0; return; }
        int last = (n - 1) % 20, first = last;
        for (int k = 1; k < Math.min(n, 20); k++) { int j = (n - 1 - k) % 20; if (ts[last] - ts[j] > 100) break; first = j; }
        long dt = ts[last] - ts[first];
        if (dt <= 0) { vx = vy = 0; return; }
        vx = Math.max(-max, Math.min(max, (xs[last] - xs[first]) * units / dt));
        vy = Math.max(-max, Math.min(max, (ys[last] - ys[first]) * units / dt));
    }
    public float getXVelocity() { return vx; }
    public float getYVelocity() { return vy; }
    public float getXVelocity(int id) { return vx; }
    public float getYVelocity(int id) { return vy; }
    public float getAxisVelocity(int a) { return a == 0 ? vx : a == 1 ? vy : 0; }
    public float getAxisVelocity(int a, int id) { return getAxisVelocity(a); }
    public boolean isAxisSupported(int a) { return a == 0 || a == 1; }
}
