package android.media;

public final class Rating implements android.os.Parcelable {
    public static final int RATING_NONE = 0, RATING_HEART = 1, RATING_THUMB_UP_DOWN = 2, RATING_3_STARS = 3, RATING_4_STARS = 4,
        RATING_5_STARS = 5, RATING_PERCENTAGE = 6;
    private final int style; private final float v;
    private Rating(int s, float v) { style = s; this.v = v; }
    public static Rating newUnratedRating(int s) { return new Rating(s, -1f); }
    public static Rating newHeartRating(boolean h) { return new Rating(RATING_HEART, h ? 1f : 0f); }
    public static Rating newThumbRating(boolean t) { return new Rating(RATING_THUMB_UP_DOWN, t ? 1f : 0f); }
    public static Rating newStarRating(int s, float r) { return new Rating(s, r); }
    public static Rating newPercentageRating(float p) { return new Rating(RATING_PERCENTAGE, p); }
    public boolean isRated() { return v >= 0; }
    public int getRatingStyle() { return style; }
    public boolean hasHeart() { return style == RATING_HEART && v == 1f; }
    public boolean isThumbUp() { return style == RATING_THUMB_UP_DOWN && v == 1f; }
    public float getStarRating() { return (style >= RATING_3_STARS && style <= RATING_5_STARS && isRated()) ? v : -1f; }
    public float getPercentRating() { return style == RATING_PERCENTAGE && isRated() ? v : -1f; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final Creator<Rating> CREATOR = new Creator<Rating>() {
        public Rating createFromParcel(android.os.Parcel p) { return null; }
        public Rating[] newArray(int n) { return new Rating[n]; }
    };
}
