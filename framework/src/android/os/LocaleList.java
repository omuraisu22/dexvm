package android.os;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Locale;

/** DexVM 版。言語の並び */
public final class LocaleList implements Parcelable {
    private static LocaleList def;
    private final Locale[] list;
    public LocaleList(Locale... l) { list = l == null ? new Locale[0] : l.clone(); }
    public static LocaleList getEmptyLocaleList() { return new LocaleList(); }
    public static LocaleList forLanguageTags(String tags) {
        if (tags == null || tags.isEmpty()) return new LocaleList();
        ArrayList<Locale> ls = new ArrayList<>();
        for (String t : tags.split(",")) ls.add(Locale.forLanguageTag(t.trim()));
        return new LocaleList(ls.toArray(new Locale[0]));
    }
    public static LocaleList getDefault() { return def != null ? def : new LocaleList(Locale.getDefault()); }
    public static LocaleList getAdjustedDefault() { return getDefault(); }
    public static void setDefault(LocaleList l) { def = l; if (l != null && l.size() > 0) Locale.setDefault(l.get(0)); }
    public Locale get(int i) { return i >= 0 && i < list.length ? list[i] : null; }
    public boolean isEmpty() { return list.length == 0; }
    public int size() { return list.length; }
    public int indexOf(Locale l) { for (int i = 0; i < list.length; i++) if (list[i].equals(l)) return i; return -1; }
    public Locale getFirstMatch(String[] tags) { return list.length > 0 ? list[0] : null; }
    public String toLanguageTags() {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < list.length; i++) { if (i > 0) b.append(','); b.append(list[i].toLanguageTag()); }
        return b.toString();
    }
    public boolean equals(Object o) { return o instanceof LocaleList && Arrays.equals(list, ((LocaleList) o).list); }
    public int hashCode() { return Arrays.hashCode(list); }
    public String toString() { return "[" + toLanguageTags() + "]"; }
    public int describeContents() { return 0; }
    public void writeToParcel(Parcel p, int f) {}
}
