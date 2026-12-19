package android.graphics;
public final class RenderNode {
    public RenderNode(String n) {}
    public boolean setPosition(int l, int t, int r, int b) { return true; }
    public boolean hasDisplayList() { return false; }
    public void discardDisplayList() {}
    public boolean setAlpha(float a) { return true; }
    public boolean setElevation(float e) { return true; }
    public boolean setClipToOutline(boolean b) { return true; }
    public boolean setOutline(Outline o) { return true; }
    public boolean setHasOverlappingRendering(boolean b) { return true; }
}
