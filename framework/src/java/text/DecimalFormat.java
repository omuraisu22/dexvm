package java.text;

import java.math.RoundingMode;
import java.util.Currency;
import java.util.Locale;

/** DexVM: ICU を使わない DecimalFormat（よく使う書き方だけ: #,##0.00・%・‰・前後の文字・E） */
public class DecimalFormat extends NumberFormat {
    private DecimalFormatSymbols symbols;
    private String posPrefix = "", posSuffix = "", negPrefix = "-", negSuffix = "";
    private boolean negExplicit;
    private int multiplier = 1;
    private int groupingSize = 3;
    private boolean decimalAlwaysShown;
    private boolean parseBigDecimal;
    private int minExpDigits = 0;   // 0 なら指数なし
    private RoundingMode rounding = RoundingMode.HALF_EVEN;

    public DecimalFormat() { this("#,##0.###", DecimalFormatSymbols.getInstance()); }
    public DecimalFormat(String pattern) { this(pattern, DecimalFormatSymbols.getInstance()); }
    public DecimalFormat(String pattern, DecimalFormatSymbols symbols) {
        this.symbols = (DecimalFormatSymbols) symbols.clone();
        applyPattern(pattern);
    }

    // MARK: 書き方（パターン）
    public void applyLocalizedPattern(String p) { applyPattern(p); }
    public void applyPattern(String pattern) {
        String[] parts = splitTop(pattern);
        String[] pos = parseOne(parts[0], true);
        posPrefix = pos[0]; posSuffix = pos[1];
        if (parts[1] != null) {
            String[] neg = parseOne(parts[1], false);
            negPrefix = neg[0]; negSuffix = neg[1]; negExplicit = true;
        } else {
            negPrefix = symbols.getMinusSign() + posPrefix; negSuffix = posSuffix; negExplicit = false;
        }
    }

    private static String[] splitTop(String p) {
        boolean q = false;
        for (int i = 0; i < p.length(); i++) {
            char c = p.charAt(i);
            if (c == '\'') q = !q;
            else if (c == ';' && !q) return new String[] { p.substring(0, i), p.substring(i + 1) };
        }
        return new String[] { p, null };
    }

    /** 前の文字・数字の部分・後ろの文字。数字の部分は positive のときだけ桁数などに使う */
    private String[] parseOne(String p, boolean setDigits) {
        StringBuilder pre = new StringBuilder(), suf = new StringBuilder();
        int i = 0, n = p.length();
        boolean q = false;
        // 前
        for (; i < n; i++) {
            char c = p.charAt(i);
            if (c == '\'') { if (i + 1 < n && p.charAt(i + 1) == '\'') { pre.append('\''); i++; } else q = !q; continue; }
            if (!q && (c == '#' || c == '0' || c == ',' || c == '.')) break;
            pre.append(special(c, q));
        }
        // 数字
        int start = i;
        while (i < n && "#0,.E".indexOf(p.charAt(i)) >= 0) {
            if (p.charAt(i) == 'E') { i++; while (i < n && p.charAt(i) == '0') i++; break; }
            i++;
        }
        String num = p.substring(start, i);
        // 後ろ
        q = false;
        for (; i < n; i++) {
            char c = p.charAt(i);
            if (c == '\'') { if (i + 1 < n && p.charAt(i + 1) == '\'') { suf.append('\''); i++; } else q = !q; continue; }
            suf.append(special(c, q));
        }
        if (setDigits) {
            String mant = num, exp = null;
            int e = num.indexOf('E');
            if (e >= 0) { mant = num.substring(0, e); exp = num.substring(e + 1); }
            int dot = mant.indexOf('.');
            String ip = dot >= 0 ? mant.substring(0, dot) : mant, fp = dot >= 0 ? mant.substring(dot + 1) : "";
            int minI = 0;
            for (char c : ip.toCharArray()) if (c == '0') minI++;
            int minF = 0, maxF = 0;
            for (char c : fp.toCharArray()) { if (c == '0') { minF++; maxF++; } else if (c == '#') maxF++; }
            int lastComma = ip.lastIndexOf(',');
            setGroupingUsed(lastComma >= 0);
            if (lastComma >= 0) groupingSize = ip.length() - lastComma - 1;
            super.setMinimumIntegerDigits(minI);
            super.setMaximumIntegerDigits(exp != null ? Math.max(1, ip.replace(",", "").length()) : Integer.MAX_VALUE);
            super.setMinimumFractionDigits(minF);
            super.setMaximumFractionDigits(maxF);
            decimalAlwaysShown = dot >= 0 && fp.isEmpty();
            minExpDigits = exp != null ? Math.max(1, exp.length()) : 0;
            String all = pre.toString() + suf;
            multiplier = all.indexOf(symbols.getPercent()) >= 0 ? 100 : all.indexOf(symbols.getPerMill()) >= 0 ? 1000 : 1;
        }
        return new String[] { pre.toString(), suf.toString() };
    }

    private String special(char c, boolean quoted) {
        if (quoted) return String.valueOf(c);
        switch (c) {
            case '%': return symbols.getPercent() + "";
            case '‰': return symbols.getPerMill() + "";
            case '¤': return symbols.getCurrencySymbol();
            case '-': return symbols.getMinusSign() + "";
            default: return String.valueOf(c);
        }
    }

    public String toPattern() {
        StringBuilder b = new StringBuilder(posPrefix);
        if (isGroupingUsed()) { b.append("#,"); for (int i = 1; i < groupingSize; i++) b.append('#'); }
        for (int i = 0; i < Math.max(1, getMinimumIntegerDigits()); i++) b.append(i == 0 && getMinimumIntegerDigits() == 0 ? '#' : '0');
        if (getMaximumFractionDigits() > 0 || decimalAlwaysShown) {
            b.append('.');
            for (int i = 0; i < getMaximumFractionDigits(); i++) b.append(i < getMinimumFractionDigits() ? '0' : '#');
        }
        if (minExpDigits > 0) { b.append('E'); for (int i = 0; i < minExpDigits; i++) b.append('0'); }
        b.append(posSuffix);
        if (negExplicit) b.append(';').append(negPrefix).append('#').append(negSuffix);
        return b.toString();
    }
    public String toLocalizedPattern() { return toPattern(); }

    // MARK: 数を文字に
    @Override public StringBuffer format(double number, StringBuffer out, FieldPosition pos) {
        if (Double.isNaN(number)) return out.append(symbols.getNaN());
        boolean neg = number < 0 || (number == 0 && 1 / number < 0);
        double v = Math.abs(number) * multiplier;
        out.append(neg ? negPrefix : posPrefix);
        if (Double.isInfinite(v)) out.append(symbols.getInfinity());
        else formatDigits(digitsOf(Double.toString(v)), out);
        out.append(neg ? negSuffix : posSuffix);
        return out;
    }

    @Override public StringBuffer format(long number, StringBuffer out, FieldPosition pos) {
        boolean neg = number < 0;
        String s = Long.toString(number);
        if (neg) s = s.substring(1);
        Digits d = new Digits(); d.digits = s; d.point = s.length();
        if (multiplier != 1) { for (int m = multiplier; m > 1; m /= 10) { d.digits += "0"; d.point++; } }
        out.append(neg ? negPrefix : posPrefix);
        formatDigits(d, out);
        out.append(neg ? negSuffix : posSuffix);
        return out;
    }

    @Override public StringBuffer format(Object number, StringBuffer out, FieldPosition pos) {
        if (number instanceof Long || number instanceof Integer || number instanceof Short || number instanceof Byte
                || number instanceof java.util.concurrent.atomic.AtomicInteger || number instanceof java.util.concurrent.atomic.AtomicLong) {
            return format(((Number) number).longValue(), out, pos);
        }
        if (number instanceof java.math.BigInteger && ((java.math.BigInteger) number).bitLength() < 64) return format(((Number) number).longValue(), out, pos);
        if (number instanceof Number) return format(((Number) number).doubleValue(), out, pos);
        throw new IllegalArgumentException("Cannot format given Object as a Number");
    }

    /** 10 進の数字の並びと、小数点の位置 */
    private static final class Digits { String digits; int point; }

    private static Digits digitsOf(String s) {
        // "123.45" や "1.2345E-5" の形
        int e = s.indexOf('E');
        int exp = 0;
        if (e >= 0) { exp = Integer.parseInt(s.substring(e + 1)); s = s.substring(0, e); }
        int dot = s.indexOf('.');
        String ds = dot >= 0 ? s.substring(0, dot) + s.substring(dot + 1) : s;
        int point = (dot >= 0 ? dot : s.length()) + exp;
        // 先頭の 0 を取る
        int k = 0;
        while (k < ds.length() - 1 && ds.charAt(k) == '0') { k++; point--; }
        ds = ds.substring(k);
        Digits d = new Digits();
        if (point < 0) { StringBuilder z = new StringBuilder(); for (int i = point; i < 0; i++) z.append('0'); ds = z + ds; point = 0; }
        d.digits = ds; d.point = point;
        return d;
    }

    private void formatDigits(Digits d, StringBuffer out) {
        if (minExpDigits > 0) { formatExp(d, out); return; }
        int maxF = getMaximumFractionDigits(), minF = getMinimumFractionDigits();
        String ds = d.digits; int point = d.point;
        while (ds.length() < point) ds += "0";
        // 丸め
        int keep = point + maxF;
        if (keep < ds.length()) {
            ds = round(ds, keep, rounding);
            if (ds.length() > keep) { point++; keep++; }   // 繰り上がりで 1 桁増えた
            ds = ds.substring(0, Math.min(ds.length(), keep));
        }
        String ip = ds.substring(0, Math.min(point, ds.length()));
        String fp = ds.length() > point ? ds.substring(point) : "";
        // 小数の後ろの 0 を取る（minF までは残す）
        int fl = fp.length();
        while (fl > minF && fp.charAt(fl - 1) == '0') fl--;
        fp = fp.substring(0, fl);
        while (fp.length() < minF) fp += "0";
        // 整数部
        int st = 0; while (st < ip.length() - 1 && ip.charAt(st) == '0') st++;
        ip = ip.substring(st);
        if (ip.equals("0") || ip.isEmpty()) ip = "";
        while (ip.length() < getMinimumIntegerDigits()) ip = "0" + ip;
        if (ip.length() > getMaximumIntegerDigits()) ip = ip.substring(ip.length() - getMaximumIntegerDigits());
        if (ip.isEmpty() && fp.isEmpty()) ip = "0";
        char zero = symbols.getZeroDigit();
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < ip.length(); i++) {
            if (isGroupingUsed() && groupingSize > 0 && i > 0 && (ip.length() - i) % groupingSize == 0) b.append(symbols.getGroupingSeparator());
            b.append((char) (zero + (ip.charAt(i) - '0')));
        }
        if (!fp.isEmpty() || decimalAlwaysShown) b.append(symbols.getDecimalSeparator());
        for (int i = 0; i < fp.length(); i++) b.append((char) (zero + (fp.charAt(i) - '0')));
        out.append(b);
    }

    private void formatExp(Digits d, StringBuffer out) {
        String ds = d.digits;
        int nz = 0; while (nz < ds.length() && ds.charAt(nz) == '0') nz++;
        if (nz == ds.length()) { out.append('0'); return; }
        int intDigits = Math.max(1, getMinimumIntegerDigits());
        int exp = d.point - nz - intDigits;
        ds = ds.substring(nz);
        int keep = intDigits + getMaximumFractionDigits();
        if (keep < ds.length()) { ds = round(ds, keep, rounding); if (ds.length() > keep) { exp++; } ds = ds.substring(0, keep); }
        while (ds.length() < intDigits + getMinimumFractionDigits()) ds += "0";
        String ip = ds.substring(0, intDigits), fp = ds.substring(intDigits);
        int fl = fp.length(); while (fl > getMinimumFractionDigits() && fp.charAt(fl - 1) == '0') fl--;
        fp = fp.substring(0, fl);
        out.append(ip);
        if (!fp.isEmpty()) out.append(symbols.getDecimalSeparator()).append(fp);
        out.append(symbols.getExponentSeparator());
        if (exp < 0) { out.append(symbols.getMinusSign()); exp = -exp; }
        String es = Integer.toString(exp);
        for (int i = es.length(); i < minExpDigits; i++) out.append('0');
        out.append(es);
    }

    /** keep 桁に丸めた数字（繰り上がると 1 桁長くなる） */
    private static String round(String ds, int keep, RoundingMode mode) {
        if (keep < 0) return "0";
        char next = ds.charAt(keep);
        boolean restNonZero = false;
        for (int i = keep + 1; i < ds.length(); i++) if (ds.charAt(i) != '0') { restNonZero = true; break; }
        boolean up;
        switch (mode) {
            case UP: case CEILING: up = next != '0' || restNonZero; break;
            case DOWN: case FLOOR: up = false; break;
            case HALF_UP: up = next >= '5'; break;
            case HALF_DOWN: up = next > '5' || (next == '5' && restNonZero); break;
            case UNNECESSARY: up = false; break;
            default: // HALF_EVEN
                if (next > '5' || (next == '5' && restNonZero)) up = true;
                else if (next == '5') up = keep > 0 && ((ds.charAt(keep - 1) - '0') % 2 == 1);
                else up = false;
        }
        char[] c = ds.substring(0, keep).toCharArray();
        if (!up) return new String(c);
        int i = c.length - 1;
        while (i >= 0) { if (c[i] == '9') { c[i] = '0'; i--; } else { c[i]++; break; } }
        String r = new String(c);
        return i < 0 ? "1" + r : r;
    }

    // MARK: 文字を数に
    @Override public Number parse(String text, ParsePosition pos) {
        int i = pos.getIndex();
        boolean neg = false;
        if (!negPrefix.isEmpty() && text.startsWith(negPrefix, i) && (posPrefix.isEmpty() || !text.startsWith(posPrefix, i) || negPrefix.length() > posPrefix.length())) { neg = true; i += negPrefix.length(); }
        else if (text.startsWith(posPrefix, i)) i += posPrefix.length();
        else { pos.setErrorIndex(i); return null; }
        StringBuilder num = new StringBuilder();
        boolean dot = false, any = false;
        char gs = symbols.getGroupingSeparator(), dsep = symbols.getDecimalSeparator(), zero = symbols.getZeroDigit();
        for (; i < text.length(); i++) {
            char c = text.charAt(i);
            if (c >= zero && c <= zero + 9) { num.append((char) ('0' + (c - zero))); any = true; }
            else if (c >= '0' && c <= '9') { num.append(c); any = true; }
            else if (c == dsep && !dot && !isParseIntegerOnly()) { num.append('.'); dot = true; }
            else if (c == gs && isGroupingUsed()) continue;
            else break;
        }
        if (!any) { pos.setErrorIndex(i); return null; }
        String suf = neg ? negSuffix : posSuffix;
        if (!suf.isEmpty() && text.startsWith(suf, i)) i += suf.length();
        pos.setIndex(i);
        double d = Double.parseDouble(num.toString());
        if (neg) d = -d;
        if (multiplier != 1) d /= multiplier;
        if (parseBigDecimal) return new java.math.BigDecimal(d);
        if (d == Math.rint(d) && Math.abs(d) < 9.2e18 && !(d == 0 && neg)) return (long) d;
        return d;
    }

    // MARK: 設定
    public DecimalFormatSymbols getDecimalFormatSymbols() { return (DecimalFormatSymbols) symbols.clone(); }
    public void setDecimalFormatSymbols(DecimalFormatSymbols s) { symbols = (DecimalFormatSymbols) s.clone(); }
    public String getPositivePrefix() { return posPrefix; }
    public void setPositivePrefix(String s) { posPrefix = s; }
    public String getNegativePrefix() { return negPrefix; }
    public void setNegativePrefix(String s) { negPrefix = s; negExplicit = true; }
    public String getPositiveSuffix() { return posSuffix; }
    public void setPositiveSuffix(String s) { posSuffix = s; }
    public String getNegativeSuffix() { return negSuffix; }
    public void setNegativeSuffix(String s) { negSuffix = s; negExplicit = true; }
    public int getMultiplier() { return multiplier; }
    public void setMultiplier(int m) { multiplier = m; }
    public int getGroupingSize() { return groupingSize; }
    public void setGroupingSize(int n) { groupingSize = n; }
    public boolean isDecimalSeparatorAlwaysShown() { return decimalAlwaysShown; }
    public void setDecimalSeparatorAlwaysShown(boolean b) { decimalAlwaysShown = b; }
    public boolean isParseBigDecimal() { return parseBigDecimal; }
    public void setParseBigDecimal(boolean b) { parseBigDecimal = b; }
    @Override public RoundingMode getRoundingMode() { return rounding; }
    @Override public void setRoundingMode(RoundingMode m) { if (m == null) throw new NullPointerException(); rounding = m; }
    @Override public Currency getCurrency() { return symbols.getCurrency(); }
    @Override public void setCurrency(Currency c) { symbols.setCurrency(c); }

    @Override public Object clone() {
        DecimalFormat o = (DecimalFormat) super.clone();
        o.symbols = (DecimalFormatSymbols) symbols.clone();
        return o;
    }
    @Override public boolean equals(Object o) {
        if (!(o instanceof DecimalFormat)) return false;
        DecimalFormat d = (DecimalFormat) o;
        return super.equals(o) && toPattern().equals(d.toPattern()) && multiplier == d.multiplier;
    }
    @Override public int hashCode() { return super.hashCode() * 37 + posPrefix.hashCode(); }
}
