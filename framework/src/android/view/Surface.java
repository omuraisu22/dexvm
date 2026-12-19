package android.view;

/** 絵の出し先。DexVM では「どの View に動画を出すか」を覚えるだけ */
public class Surface implements android.os.Parcelable {
    public static final int ROTATION_0 = 0, ROTATION_90 = 1, ROTATION_180 = 2, ROTATION_270 = 3;
    public static final int FRAME_RATE_COMPATIBILITY_DEFAULT = 0, FRAME_RATE_COMPATIBILITY_FIXED_SOURCE = 1;
    public static final int CHANGE_FRAME_RATE_ONLY_IF_SEAMLESS = 0, CHANGE_FRAME_RATE_ALWAYS = 1;
    /** 動画を出す View（無ければ null） */
    public View dexvmView;
    private boolean valid = true;
    public Surface() {}
    public Surface(android.graphics.SurfaceTexture t) { if (t != null) dexvmView = t.dexvmView; }
    public Surface(View v) { dexvmView = v; }
    public boolean isValid() { return valid; }
    public void release() { valid = false; }
    public android.graphics.Canvas lockCanvas(android.graphics.Rect r) { return new android.graphics.Canvas(); }
    public android.graphics.Canvas lockHardwareCanvas() { return new android.graphics.Canvas(); }
    public void unlockCanvasAndPost(android.graphics.Canvas c) {}
    public void setFrameRate(float f, int c) {}
    public void setFrameRate(float f, int c, int s) {}
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final Creator<Surface> CREATOR = new Creator<Surface>() {
        public Surface createFromParcel(android.os.Parcel p) { return new Surface(); }
        public Surface[] newArray(int n) { return new Surface[n]; }
    };
}
