package dexvm;

/** String.CASE_INSENSITIVE_ORDER の中身（String は Swift で作っているので、ここに置く） */
public final class CaseInsensitiveOrder implements java.util.Comparator<String>, java.io.Serializable {
    public int compare(String a, String b) { return a.compareToIgnoreCase(b); }
}
