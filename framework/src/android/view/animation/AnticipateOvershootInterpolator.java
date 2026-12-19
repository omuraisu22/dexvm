package android.view.animation;

public class AnticipateOvershootInterpolator extends BaseInterpolator {
    public AnticipateOvershootInterpolator() {}
    public AnticipateOvershootInterpolator(float x) {}
    public float getInterpolation(float t) { return t; }
}
