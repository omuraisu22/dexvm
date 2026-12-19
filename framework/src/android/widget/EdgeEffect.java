package android.widget;
/** 端まで引っぱったときの光。DexVM では描かない */
public class EdgeEffect {
    public static final int TYPE_GLOW = 0, TYPE_STRETCH = 1;
    private boolean finished = true;
    private int color;
    public EdgeEffect(android.content.Context c) {}
    public EdgeEffect(android.content.Context c, android.util.AttributeSet a) {}
    public void setSize(int w, int h) {}
    public boolean isFinished() { return finished; }
    public void finish() { finished = true; }
    public void onPull(float d) {}
    public void onPull(float d, float x) {}
    public float onPullDistance(float d, float x) { return 0; }
    public float getDistance() { return 0; }
    public void onRelease() { finished = true; }
    public void onAbsorb(int v) {}
    public void setColor(int c) { color = c; }
    public int getColor() { return color; }
    public void setBlendMode(android.graphics.BlendMode m) {}
    public int getMaxHeight() { return 0; }
    public int getType() { return TYPE_GLOW; }
    public void setType(int t) {}
    public boolean draw(android.graphics.Canvas c) { return false; }
}
