package android.media;

/** 絵 1 枚（DexVM では中身は渡さない） */
public abstract class Image implements AutoCloseable {
    public abstract static class Plane {
        public abstract int getPixelStride();
        public abstract int getRowStride();
        public abstract java.nio.ByteBuffer getBuffer();
    }
    protected Image() {}
    public abstract int getFormat();
    public abstract int getWidth();
    public abstract int getHeight();
    public abstract long getTimestamp();
    public abstract Plane[] getPlanes();
    public abstract void close();
    public android.graphics.Rect getCropRect() { return new android.graphics.Rect(0, 0, getWidth(), getHeight()); }
    public void setCropRect(android.graphics.Rect r) {}
    public void setTimestamp(long t) {}
}
