package android.graphics;
public class ComposeShader extends Shader {
    public ComposeShader(Shader a, Shader b, PorterDuff.Mode m) { dexvmColor = a.dexvmColor; }
    public ComposeShader(Shader a, Shader b, BlendMode m) { dexvmColor = a.dexvmColor; }
}
