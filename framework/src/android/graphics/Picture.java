package android.graphics;
public class Picture {
    private int w, h;
    public Canvas beginRecording(int w, int h) { this.w = w; this.h = h; return null; }
    public void endRecording() {}
    public int getWidth() { return w; } public int getHeight() { return h; }
    public void draw(Canvas c) {}
}
