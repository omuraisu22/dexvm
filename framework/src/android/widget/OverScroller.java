package android.widget;

import android.content.Context;
import android.view.animation.Interpolator;

/** DexVM 版。スクロールの動きは時間をかけず、すぐ終わりの位置になる */
public class OverScroller {
    private int sx, sy, cx, cy, fx, fy; private boolean done = true;
    public OverScroller(Context c) {}
    public OverScroller(Context c, Interpolator i) {}
    public OverScroller(Context c, Interpolator i, float bx, float by) {}
    public OverScroller(Context c, Interpolator i, float bx, float by, boolean f) {}
    public final boolean isFinished() { return done; }
    public final void forceFinished(boolean f) { done = f; }
    public final int getCurrX() { return cx; }
    public final int getCurrY() { return cy; }
    public final int getStartX() { return sx; }
    public final int getStartY() { return sy; }
    public final int getFinalX() { return fx; }
    public final int getFinalY() { return fy; }
    public float getCurrVelocity() { return 0; }
    public final void setFriction(float f) {}
    public boolean computeScrollOffset() { if (done) return false; cx = fx; cy = fy; done = true; return true; }
    public void startScroll(int x, int y, int dx, int dy) { startScroll(x, y, dx, dy, 250); }
    public void startScroll(int x, int y, int dx, int dy, int d) { sx = cx = x; sy = cy = y; fx = x + dx; fy = y + dy; done = false; }
    public boolean springBack(int x, int y, int minX, int maxX, int minY, int maxY) {
        sx = cx = x; sy = cy = y; fx = Math.max(minX, Math.min(maxX, x)); fy = Math.max(minY, Math.min(maxY, y)); done = fx == x && fy == y; return !done;
    }
    public void fling(int x, int y, int vx, int vy, int minX, int maxX, int minY, int maxY) { fling(x, y, vx, vy, minX, maxX, minY, maxY, 0, 0); }
    public void fling(int x, int y, int vx, int vy, int minX, int maxX, int minY, int maxY, int ox, int oy) {
        sx = cx = x; sy = cy = y;
        fx = Math.max(minX, Math.min(maxX, x + vx / 4)); fy = Math.max(minY, Math.min(maxY, y + vy / 4)); done = false;
    }
    public void notifyHorizontalEdgeReached(int a, int b, int o) {}
    public void notifyVerticalEdgeReached(int a, int b, int o) {}
    public boolean isOverScrolled() { return false; }
    public void abortAnimation() { cx = fx; cy = fy; done = true; }
    public int timePassed() { return 0; }
}
