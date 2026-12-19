package android.media;

import android.graphics.Bitmap;
import android.net.Uri;
import android.os.Bundle;

/** DexVM 版。曲などの説明（題名・アイコンなど）を持つだけ */
public class MediaDescription implements android.os.Parcelable {
    public static final long BT_FOLDER_TYPE_MIXED = 0, BT_FOLDER_TYPE_TITLES = 1, BT_FOLDER_TYPE_ALBUMS = 2, BT_FOLDER_TYPE_ARTISTS = 3,
        BT_FOLDER_TYPE_GENRES = 4, BT_FOLDER_TYPE_PLAYLISTS = 5, BT_FOLDER_TYPE_YEARS = 6;
    public static final String EXTRA_BT_FOLDER_TYPE = "android.media.extra.BT_FOLDER_TYPE";
    String id; CharSequence title, subtitle, description; Bitmap icon; Uri iconUri, mediaUri; Bundle extras;
    MediaDescription() {}
    public String getMediaId() { return id; }
    public CharSequence getTitle() { return title; }
    public CharSequence getSubtitle() { return subtitle; }
    public CharSequence getDescription() { return description; }
    public Bitmap getIconBitmap() { return icon; }
    public Uri getIconUri() { return iconUri; }
    public Uri getMediaUri() { return mediaUri; }
    public Bundle getExtras() { return extras; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public String toString() { return title + ", " + subtitle + ", " + description; }
    public static final Creator<MediaDescription> CREATOR = new Creator<MediaDescription>() {
        public MediaDescription createFromParcel(android.os.Parcel p) { return new MediaDescription(); }
        public MediaDescription[] newArray(int n) { return new MediaDescription[n]; }
    };
    public static class Builder {
        private final MediaDescription d = new MediaDescription();
        public Builder() {}
        public Builder setMediaId(String s) { d.id = s; return this; }
        public Builder setTitle(CharSequence s) { d.title = s; return this; }
        public Builder setSubtitle(CharSequence s) { d.subtitle = s; return this; }
        public Builder setDescription(CharSequence s) { d.description = s; return this; }
        public Builder setIconBitmap(Bitmap b) { d.icon = b; return this; }
        public Builder setIconUri(Uri u) { d.iconUri = u; return this; }
        public Builder setMediaUri(Uri u) { d.mediaUri = u; return this; }
        public Builder setExtras(Bundle b) { d.extras = b; return this; }
        public MediaDescription build() { MediaDescription r = new MediaDescription(); r.id = d.id; r.title = d.title; r.subtitle = d.subtitle;
            r.description = d.description; r.icon = d.icon; r.iconUri = d.iconUri; r.mediaUri = d.mediaUri; r.extras = d.extras; return r; }
    }
}
