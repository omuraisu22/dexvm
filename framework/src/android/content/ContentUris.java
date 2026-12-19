package android.content;

import android.net.Uri;

public class ContentUris {
    public ContentUris() {}
    public static long parseId(Uri uri) { String s = uri.getLastPathSegment(); return s == null ? -1 : Long.parseLong(s); }
    public static Uri.Builder appendId(Uri.Builder b, long id) { return b.appendEncodedPath(String.valueOf(id)); }
    public static Uri withAppendedId(Uri uri, long id) { return appendId(uri.buildUpon(), id).build(); }
    public static Uri removeId(Uri uri) {
        String s = uri.getLastPathSegment();
        if (s == null) throw new UnsupportedOperationException("No path segments to remove");
        Long.parseLong(s);
        java.util.List<String> segs = uri.getPathSegments();
        Uri.Builder b = uri.buildUpon().path(null);
        for (int i = 0; i < segs.size() - 1; i++) b.appendPath(segs.get(i));
        return b.build();
    }
}
