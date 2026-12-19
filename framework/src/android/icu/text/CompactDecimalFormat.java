package android.icu.text;

import java.util.Locale;

/** DexVM 版。数を短く書く（日本語・中国語は 万・億、ほかは K・M・B）。小数は 1 けた（3 けた未満の時だけ） */
public class CompactDecimalFormat {
    public enum CompactStyle { SHORT, LONG }
    private final Locale locale;
    private final CompactStyle style;
    protected CompactDecimalFormat(Locale locale, CompactStyle style) { this.locale = locale; this.style = style; }
    public static CompactDecimalFormat getInstance(Locale locale, CompactStyle style) {
        return new CompactDecimalFormat(locale == null ? Locale.getDefault() : locale, style);
    }
    public static CompactDecimalFormat getInstance(android.icu.util.ULocale locale, CompactStyle style) { return getInstance(Locale.getDefault(), style); }
    public final String format(long n) { return format((double) n); }
    public final String format(double n) {
        String lang = locale.getLanguage();
        String sign = n < 0 ? "-" : ""; double a = Math.abs(n);
        if (lang.equals("ja") || lang.equals("zh")) {
            boolean ja = lang.equals("ja");
            if (a >= 1e12) return sign + num(a / 1e12) + "兆";
            if (a >= 1e8) return sign + num(a / 1e8) + (ja ? "億" : "亿");
            if (a >= 1e4) return sign + num(a / 1e4) + (ja ? "万" : "万");
            return sign + num(a);
        }
        if (lang.equals("ko")) {
            if (a >= 1e8) return sign + num(a / 1e8) + "억";
            if (a >= 1e4) return sign + num(a / 1e4) + "만";
            return sign + num(a);
        }
        boolean lng = style == CompactStyle.LONG;
        if (a >= 1e12) return sign + num(a / 1e12) + (lng ? " trillion" : "T");
        if (a >= 1e9) return sign + num(a / 1e9) + (lng ? " billion" : "B");
        if (a >= 1e6) return sign + num(a / 1e6) + (lng ? " million" : "M");
        if (a >= 1e3) return sign + num(a / 1e3) + (lng ? " thousand" : "K");
        return sign + num(a);
    }
    public String format(Object o) { return o instanceof Number ? format(((Number) o).doubleValue()) : String.valueOf(o); }
    private static String num(double x) {
        if (x >= 100) return Long.toString(Math.round(x));
        double r = Math.floor(x * 10) / 10;   // 切り捨て（本物と同じ）
        long whole = (long) r;
        if (r == whole) return Long.toString(whole);
        return whole + "." + Math.round((r - whole) * 10);
    }
    public void setMaximumFractionDigits(int n) {}
    public void setMinimumFractionDigits(int n) {}
    public void setGroupingUsed(boolean b) {}
}
