package android.graphics.drawable;
import java.util.ArrayList;
public class LevelListDrawable extends DrawableContainer {
    private final ArrayList<int[]> ranges = new ArrayList<>();
    public void addLevel(int lo, int hi, Drawable d) { ranges.add(new int[] { lo, hi }); addChild(d); onLevelChange(getLevel()); }
    @Override protected boolean onLevelChange(int l) {
        for (int i = 0; i < ranges.size(); i++) if (l >= ranges.get(i)[0] && l <= ranges.get(i)[1]) return selectDrawable(i);
        return selectDrawable(-1);
    }
}
