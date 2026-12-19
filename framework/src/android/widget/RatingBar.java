package android.widget;
import android.content.Context;
import android.util.AttributeSet;
public class RatingBar extends AbsSeekBar {
    public interface OnRatingBarChangeListener { void onRatingChanged(RatingBar r, float v, boolean fromUser); }
    private int stars = 5; private float step = 0.5f, rating;
    public RatingBar(Context c) { super(c); }
    public RatingBar(Context c, AttributeSet a) { super(c, a); }
    public RatingBar(Context c, AttributeSet a, int s) { super(c, a, s); }
    public void setNumStars(int n) { stars = n; }
    public int getNumStars() { return stars; }
    public void setRating(float r) { rating = r; }
    public float getRating() { return rating; }
    public void setStepSize(float s) { step = s; }
    public float getStepSize() { return step; }
    public void setIsIndicator(boolean b) {}
    public void setOnRatingBarChangeListener(OnRatingBarChangeListener l) {}
}
