package android.graphics.drawable;
import java.util.ArrayList;
public class StateListDrawable extends DrawableContainer {
    private final ArrayList<int[]> specs = new ArrayList<>();
    public StateListDrawable() {}
    public void addState(int[] spec, Drawable d) { specs.add(spec); addChild(d); onStateChange(getState()); }
    public int getStateCount() { return specs.size(); }
    public int[] getStateSet(int i) { return specs.get(i); }
    public Drawable getStateDrawable(int i) { return children.get(i); }
    public int findStateDrawableIndex(int[] s) { return indexOf(s); }
    int indexOf(int[] state) {
        for (int i = 0; i < specs.size(); i++) if (android.util.StateSet.stateSetMatches(specs.get(i), state)) return i;
        return -1;
    }
    @Override public boolean isStateful() { return true; }
    @Override protected boolean onStateChange(int[] s) { return selectDrawable(indexOf(s)); }
}
