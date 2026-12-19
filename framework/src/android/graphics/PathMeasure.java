package android.graphics;
/** DexVM 版。長さなどはわからないので 0 */
public class PathMeasure {
    public PathMeasure() {}
    public PathMeasure(Path p, boolean closed) {}
    public void setPath(Path p, boolean closed) {}
    public float getLength() { return 0; }
    public boolean getPosTan(float d, float[] pos, float[] tan) { return false; }
    public boolean getMatrix(float d, Matrix m, int f) { return false; }
    public boolean getSegment(float a, float b, Path dst, boolean move) { return false; }
    public boolean isClosed() { return false; }
    public boolean nextContour() { return false; }
}
