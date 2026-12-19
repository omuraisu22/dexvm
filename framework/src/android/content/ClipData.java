package android.content;
import java.util.ArrayList;
public class ClipData implements android.os.Parcelable {
    private final ClipDescription desc;
    private final ArrayList<Item> items = new ArrayList<>();
    public ClipData(CharSequence label, String[] types, Item item) { desc = new ClipDescription(label, types); items.add(item); }
    public ClipData(ClipDescription d, Item item) { desc = d; items.add(item); }
    public ClipData(ClipData o) { desc = o.desc; items.addAll(o.items); }
    public static ClipData newPlainText(CharSequence label, CharSequence text) { return new ClipData(label, new String[] { ClipDescription.MIMETYPE_TEXT_PLAIN }, new Item(text)); }
    public static ClipData newHtmlText(CharSequence label, CharSequence text, String html) { return new ClipData(label, new String[] { ClipDescription.MIMETYPE_TEXT_HTML }, new Item(text, html)); }
    public static ClipData newIntent(CharSequence label, Intent i) { return new ClipData(label, new String[] { ClipDescription.MIMETYPE_TEXT_INTENT }, new Item(i)); }
    public static ClipData newRawUri(CharSequence label, android.net.Uri u) { return new ClipData(label, new String[] { ClipDescription.MIMETYPE_TEXT_URILIST }, new Item(u)); }
    public static ClipData newUri(ContentResolver r, CharSequence label, android.net.Uri u) { return newRawUri(label, u); }
    public ClipDescription getDescription() { return desc; }
    public void addItem(Item i) { items.add(i); }
    public void addItem(ContentResolver r, Item i) { items.add(i); }
    public int getItemCount() { return items.size(); }
    public Item getItemAt(int i) { return items.get(i); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static class Item {
        final CharSequence text; final String html; final Intent intent; final android.net.Uri uri;
        public Item(CharSequence t) { this(t, null, null, null); }
        public Item(CharSequence t, String h) { this(t, h, null, null); }
        public Item(Intent i) { this(null, null, i, null); }
        public Item(android.net.Uri u) { this(null, null, null, u); }
        public Item(CharSequence t, Intent i, android.net.Uri u) { this(t, null, i, u); }
        public Item(CharSequence t, String h, Intent i, android.net.Uri u) { text = t; html = h; intent = i; uri = u; }
        public CharSequence getText() { return text; }
        public String getHtmlText() { return html; }
        public Intent getIntent() { return intent; }
        public android.net.Uri getUri() { return uri; }
        public CharSequence coerceToText(Context c) { return text != null ? text : uri != null ? uri.toString() : ""; }
    }
}
