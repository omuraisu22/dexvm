package android.view.animation;

import java.util.ArrayList;
import java.util.List;

public class AnimationSet extends Animation {
    private final ArrayList<Animation> list = new ArrayList<>();
    private final boolean share;
    public AnimationSet(boolean shareInterpolator) { share = shareInterpolator; }
    public AnimationSet(android.content.Context c, android.util.AttributeSet a) { share = true; }
    public void addAnimation(Animation a) { list.add(a); if (a.computeDurationHint() > duration) duration = a.computeDurationHint(); }
    public List<Animation> getAnimations() { return list; }
    public boolean getTransformation(long now, Transformation out) {
        boolean more = false;
        Transformation t = new Transformation();
        for (Animation a : list) { t.clear(); more |= a.getTransformation(now, t); out.compose(t); }
        if (!started) { started = true; if (listener != null) listener.onAnimationStart(this); }
        if (!more && !ended) { ended = true; if (listener != null) listener.onAnimationEnd(this); }
        return more;
    }
    public void reset() { super.reset(); for (Animation a : list) a.reset(); }
}
