package android.view;
public class GestureDetector {
    public interface OnGestureListener {
        boolean onDown(MotionEvent e); void onShowPress(MotionEvent e); boolean onSingleTapUp(MotionEvent e);
        boolean onScroll(MotionEvent e1, MotionEvent e2, float dx, float dy); void onLongPress(MotionEvent e);
        boolean onFling(MotionEvent e1, MotionEvent e2, float vx, float vy);
    }
    public interface OnDoubleTapListener { boolean onSingleTapConfirmed(MotionEvent e); boolean onDoubleTap(MotionEvent e); boolean onDoubleTapEvent(MotionEvent e); }
    public interface OnContextClickListener { boolean onContextClick(MotionEvent e); }
    public static class SimpleOnGestureListener implements OnGestureListener, OnDoubleTapListener, OnContextClickListener {
        public boolean onSingleTapUp(MotionEvent e) { return false; }
        public void onLongPress(MotionEvent e) {}
        public boolean onScroll(MotionEvent e1, MotionEvent e2, float dx, float dy) { return false; }
        public boolean onFling(MotionEvent e1, MotionEvent e2, float vx, float vy) { return false; }
        public void onShowPress(MotionEvent e) {}
        public boolean onDown(MotionEvent e) { return false; }
        public boolean onDoubleTap(MotionEvent e) { return false; }
        public boolean onDoubleTapEvent(MotionEvent e) { return false; }
        public boolean onSingleTapConfirmed(MotionEvent e) { return false; }
        public boolean onContextClick(MotionEvent e) { return false; }
    }
    private final OnGestureListener l; private OnDoubleTapListener dl;
    private MotionEvent down; private float lx, ly; private boolean moved; private long lastUp;
    private final VelocityTracker vt = VelocityTracker.obtain();
    public GestureDetector(OnGestureListener l) { this(null, l, null); }
    public GestureDetector(OnGestureListener l, android.os.Handler h) { this(null, l, h); }
    public GestureDetector(android.content.Context c, OnGestureListener l) { this(c, l, null); }
    public GestureDetector(android.content.Context c, OnGestureListener l, android.os.Handler h) { this.l = l; if (l instanceof OnDoubleTapListener) dl = (OnDoubleTapListener) l; }
    public GestureDetector(android.content.Context c, OnGestureListener l, android.os.Handler h, boolean u) { this(c, l, h); }
    public void setOnDoubleTapListener(OnDoubleTapListener d) { dl = d; }
    public void setContextClickListener(OnContextClickListener c) {}
    public void setIsLongpressEnabled(boolean b) {}
    public boolean isLongpressEnabled() { return false; }
    public boolean onGenericMotionEvent(MotionEvent e) { return false; }
    public boolean onTouchEvent(MotionEvent e) {
        vt.addMovement(e);
        boolean h = false;
        switch (e.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                down = MotionEvent.obtain(e); lx = e.getX(); ly = e.getY(); moved = false;
                if (dl != null && e.getEventTime() - lastUp < 300) h |= dl.onDoubleTap(e);
                h |= l.onDown(e); break;
            case MotionEvent.ACTION_MOVE: {
                float dx = lx - e.getX(), dy = ly - e.getY();
                if (!moved && down != null && Math.hypot(e.getX() - down.getX(), e.getY() - down.getY()) > 16) moved = true;
                if (moved) { h = l.onScroll(down, e, dx, dy); lx = e.getX(); ly = e.getY(); }
                break;
            }
            case MotionEvent.ACTION_UP:
                if (!moved) { h = l.onSingleTapUp(e); if (dl != null) dl.onSingleTapConfirmed(e); }
                else { vt.computeCurrentVelocity(1000); if (Math.abs(vt.getXVelocity()) > 100 || Math.abs(vt.getYVelocity()) > 100) h = l.onFling(down, e, vt.getXVelocity(), vt.getYVelocity()); }
                lastUp = e.getEventTime(); break;
        }
        return h;
    }
}
