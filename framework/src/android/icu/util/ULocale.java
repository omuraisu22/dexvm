package android.icu.util;

/** DexVM 版（java.util.Locale の包み） */
public final class ULocale implements java.io.Serializable, Comparable<ULocale> {
    private final java.util.Locale l;
    public ULocale(String s) { l = java.util.Locale.forLanguageTag(s.replace('_', '-')); }
    private ULocale(java.util.Locale l) { this.l = l; }
    public static ULocale forLocale(java.util.Locale l) { return new ULocale(l); }
    public static ULocale getDefault() { return new ULocale(java.util.Locale.getDefault()); }
    public java.util.Locale toLocale() { return l; }
    public String getLanguage() { return l.getLanguage(); }
    public String getCountry() { return l.getCountry(); }
    public String toLanguageTag() { return l.toLanguageTag(); }
    public String toString() { return l.toString(); }
    public int compareTo(ULocale o) { return toString().compareTo(o.toString()); }
}
