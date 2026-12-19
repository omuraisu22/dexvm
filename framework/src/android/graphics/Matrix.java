package android.graphics;

/** 3x3 の行列（移動・拡大・回転） */
public class Matrix {
    float[] v = {1, 0, 0, 0, 1, 0, 0, 0, 1};
    public Matrix() {}
    public Matrix(Matrix m) { if (m != null) System.arraycopy(m.v, 0, v, 0, 9); }
    public void reset() { v = new float[]{1, 0, 0, 0, 1, 0, 0, 0, 1}; }
    public boolean isIdentity() { return v[0] == 1 && v[1] == 0 && v[2] == 0 && v[3] == 0 && v[4] == 1 && v[5] == 0; }
    private void pre(float[] m) { v = mul(v, m); }
    private void post(float[] m) { v = mul(m, v); }
    private static float[] mul(float[] a, float[] b) {
        float[] r = new float[9];
        for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) r[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
        return r;
    }
    private static float[] t(float dx, float dy) { return new float[]{1, 0, dx, 0, 1, dy, 0, 0, 1}; }
    private static float[] s(float sx, float sy, float px, float py) { return new float[]{sx, 0, px - sx * px, 0, sy, py - sy * py, 0, 0, 1}; }
    private static float[] r(float deg, float px, float py) {
        double a = Math.toRadians(deg); float c = (float) Math.cos(a), si = (float) Math.sin(a);
        return new float[]{c, -si, px - c * px + si * py, si, c, py - si * px - c * py, 0, 0, 1};
    }
    public void setTranslate(float dx, float dy) { v = t(dx, dy); }
    public void setScale(float sx, float sy) { v = s(sx, sy, 0, 0); }
    public void setScale(float sx, float sy, float px, float py) { v = s(sx, sy, px, py); }
    public void setRotate(float d) { v = r(d, 0, 0); }
    public void setRotate(float d, float px, float py) { v = r(d, px, py); }
    public boolean preTranslate(float dx, float dy) { pre(t(dx, dy)); return true; }
    public boolean postTranslate(float dx, float dy) { post(t(dx, dy)); return true; }
    public boolean preScale(float sx, float sy) { pre(s(sx, sy, 0, 0)); return true; }
    public boolean postScale(float sx, float sy) { post(s(sx, sy, 0, 0)); return true; }
    public boolean preScale(float sx, float sy, float px, float py) { pre(s(sx, sy, px, py)); return true; }
    public boolean postScale(float sx, float sy, float px, float py) { post(s(sx, sy, px, py)); return true; }
    public boolean preRotate(float d) { pre(r(d, 0, 0)); return true; }
    public boolean postRotate(float d) { post(r(d, 0, 0)); return true; }
    public boolean preRotate(float d, float px, float py) { pre(r(d, px, py)); return true; }
    public boolean postRotate(float d, float px, float py) { post(r(d, px, py)); return true; }
    public void set(Matrix m) { System.arraycopy(m.v, 0, v, 0, 9); }
    public void getValues(float[] out) { System.arraycopy(v, 0, out, 0, 9); }
    public void setValues(float[] in) { System.arraycopy(in, 0, v, 0, 9); }
    public void mapPoints(float[] pts) {
        for (int i = 0; i + 1 < pts.length; i += 2) {
            float x = pts[i], y = pts[i + 1];
            pts[i] = v[0] * x + v[1] * y + v[2]; pts[i + 1] = v[3] * x + v[4] * y + v[5];
        }
    }
    public boolean rectStaysRect() { return (v[1] == 0 && v[3] == 0) || (v[0] == 0 && v[4] == 0); }
    public boolean mapRect(RectF dst, RectF src) {
        float[] p = {src.left, src.top, src.right, src.top, src.left, src.bottom, src.right, src.bottom};
        mapPoints(p);
        float l = p[0], t = p[1], r = p[0], b = p[1];
        for (int i = 2; i < 8; i += 2) { l = Math.min(l, p[i]); r = Math.max(r, p[i]); t = Math.min(t, p[i + 1]); b = Math.max(b, p[i + 1]); }
        dst.left = l; dst.top = t; dst.right = r; dst.bottom = b;
        return rectStaysRect();
    }
    public boolean mapRect(RectF rect) { return mapRect(rect, rect); }
    public boolean preConcat(Matrix m) { pre(m.v.clone()); return true; }
    public boolean postConcat(Matrix m) { post(m.v.clone()); return true; }
    public boolean invert(Matrix inverse) {
        float a = v[0], b = v[1], c = v[2], d = v[3], e = v[4], f = v[5];
        float det = a * e - b * d;
        if (det == 0) return false;
        if (inverse != null) inverse.v = new float[]{e / det, -b / det, (b * f - c * e) / det, -d / det, a / det, (c * d - a * f) / det, 0, 0, 1};
        return true;
    }
    /** DexVM 用: a,b,c,d,e,f（canvas の setTransform の形） */
    public float[] dexvmAffine() { return new float[]{v[0], v[3], v[1], v[4], v[2], v[5]}; }
}
