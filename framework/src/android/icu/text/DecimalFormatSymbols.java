package android.icu.text;

import java.util.Locale;

/** DexVM 版（アラビア数字だけ） */
public class DecimalFormatSymbols implements Cloneable, java.io.Serializable {
    private static final String[] DIGITS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" };
    private final java.text.DecimalFormatSymbols j;
    public DecimalFormatSymbols() { this(Locale.getDefault()); }
    public DecimalFormatSymbols(Locale l) { j = java.text.DecimalFormatSymbols.getInstance(l); }
    public static DecimalFormatSymbols getInstance() { return new DecimalFormatSymbols(); }
    public static DecimalFormatSymbols getInstance(Locale l) { return new DecimalFormatSymbols(l); }
    public char getZeroDigit() { return '0'; }
    public String[] getDigitStrings() { return DIGITS.clone(); }
    public char getDecimalSeparator() { return j.getDecimalSeparator(); }
    public char getGroupingSeparator() { return j.getGroupingSeparator(); }
    public char getMinusSign() { return j.getMinusSign(); }
    public char getPercent() { return j.getPercent(); }
    public String getInfinity() { return j.getInfinity(); }
    public String getNaN() { return j.getNaN(); }
    public String getCurrencySymbol() { return j.getCurrencySymbol(); }
    public Locale getLocale() { return Locale.getDefault(); }
}
