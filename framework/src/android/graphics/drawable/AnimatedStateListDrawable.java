package android.graphics.drawable;
public class AnimatedStateListDrawable extends StateListDrawable {
    public void addState(int[] spec, Drawable d, int id) { addState(spec, d); }
    public <T extends Drawable & Animatable> void addTransition(int from, int to, T t, boolean rev) {}
}
