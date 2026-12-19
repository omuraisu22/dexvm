package android.graphics;

/** 色の変わり方（グラデーション）。DexVM ではまだ最初の色だけを使う */
public class Shader {
    public enum TileMode { CLAMP, REPEAT, MIRROR, DECAL }
    public int dexvmColor = 0xff000000;
    public void setLocalMatrix(Matrix m) {}
}
