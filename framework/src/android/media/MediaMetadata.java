package android.media;

import android.graphics.Bitmap;
import android.os.Bundle;
import java.util.Set;

public final class MediaMetadata implements android.os.Parcelable {
    public static final String METADATA_KEY_TITLE = "android.media.metadata.TITLE", METADATA_KEY_ARTIST = "android.media.metadata.ARTIST",
        METADATA_KEY_DURATION = "android.media.metadata.DURATION", METADATA_KEY_ALBUM = "android.media.metadata.ALBUM",
        METADATA_KEY_AUTHOR = "android.media.metadata.AUTHOR", METADATA_KEY_WRITER = "android.media.metadata.WRITER",
        METADATA_KEY_COMPOSER = "android.media.metadata.COMPOSER", METADATA_KEY_COMPILATION = "android.media.metadata.COMPILATION",
        METADATA_KEY_DATE = "android.media.metadata.DATE", METADATA_KEY_YEAR = "android.media.metadata.YEAR",
        METADATA_KEY_GENRE = "android.media.metadata.GENRE", METADATA_KEY_TRACK_NUMBER = "android.media.metadata.TRACK_NUMBER",
        METADATA_KEY_NUM_TRACKS = "android.media.metadata.NUM_TRACKS", METADATA_KEY_DISC_NUMBER = "android.media.metadata.DISC_NUMBER",
        METADATA_KEY_ALBUM_ARTIST = "android.media.metadata.ALBUM_ARTIST", METADATA_KEY_ART = "android.media.metadata.ART",
        METADATA_KEY_ART_URI = "android.media.metadata.ART_URI", METADATA_KEY_ALBUM_ART = "android.media.metadata.ALBUM_ART",
        METADATA_KEY_ALBUM_ART_URI = "android.media.metadata.ALBUM_ART_URI", METADATA_KEY_USER_RATING = "android.media.metadata.USER_RATING",
        METADATA_KEY_RATING = "android.media.metadata.RATING", METADATA_KEY_DISPLAY_TITLE = "android.media.metadata.DISPLAY_TITLE",
        METADATA_KEY_DISPLAY_SUBTITLE = "android.media.metadata.DISPLAY_SUBTITLE",
        METADATA_KEY_DISPLAY_DESCRIPTION = "android.media.metadata.DISPLAY_DESCRIPTION",
        METADATA_KEY_DISPLAY_ICON = "android.media.metadata.DISPLAY_ICON", METADATA_KEY_DISPLAY_ICON_URI = "android.media.metadata.DISPLAY_ICON_URI",
        METADATA_KEY_MEDIA_ID = "android.media.metadata.MEDIA_ID", METADATA_KEY_MEDIA_URI = "android.media.metadata.MEDIA_URI",
        METADATA_KEY_BT_FOLDER_TYPE = "android.media.metadata.BT_FOLDER_TYPE";
    final java.util.LinkedHashMap<String,Object> b = new java.util.LinkedHashMap<>();
    MediaMetadata() {}
    public boolean containsKey(String k) { return b.containsKey(k); }
    public CharSequence getText(String k) { Object o = b.get(k); return o instanceof CharSequence ? (CharSequence) o : null; }
    public String getString(String k) { CharSequence c = getText(k); return c == null ? null : c.toString(); }
    public long getLong(String k) { Object o = b.get(k); return o instanceof Long ? (Long) o : 0; }
    public Rating getRating(String k) { Object o = b.get(k); return o instanceof Rating ? (Rating) o : null; }
    public Bitmap getBitmap(String k) { Object o = b.get(k); return o instanceof Bitmap ? (Bitmap) o : null; }
    public int size() { return b.size(); }
    public Set<String> keySet() { return b.keySet(); }
    public MediaDescription getDescription() {
        return new MediaDescription.Builder().setMediaId(getString(METADATA_KEY_MEDIA_ID)).setTitle(getText(METADATA_KEY_TITLE))
            .setSubtitle(getText(METADATA_KEY_ARTIST)).build();
    }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final Creator<MediaMetadata> CREATOR = new Creator<MediaMetadata>() {
        public MediaMetadata createFromParcel(android.os.Parcel p) { return new MediaMetadata(); }
        public MediaMetadata[] newArray(int n) { return new MediaMetadata[n]; }
    };
    public static final class Builder {
        private final MediaMetadata m = new MediaMetadata();
        public Builder() {}
        public Builder(MediaMetadata o) { if (o != null) m.b.putAll(o.b); }
        public Builder putText(String k, CharSequence v) { m.b.put(k, v); return this; }
        public Builder putString(String k, String v) { m.b.put(k, v); return this; }
        public Builder putLong(String k, long v) { m.b.put(k, v); return this; }
        public Builder putRating(String k, Rating v) { m.b.put(k, v); return this; }
        public Builder putBitmap(String k, Bitmap v) { m.b.put(k, v); return this; }
        public MediaMetadata build() { MediaMetadata r = new MediaMetadata(); r.b.putAll(m.b); return r; }
    }
}
