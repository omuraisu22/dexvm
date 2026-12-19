package libcore.icu;

import java.util.Locale;

/** DexVM: ICU の代わり。数字の書き方（日本語・英語とも同じ形） */
public final class DecimalFormatData {
    private static final DecimalFormatData INSTANCE = new DecimalFormatData();
    private DecimalFormatData() {}
    public static DecimalFormatData getInstance(Locale l) { return INSTANCE; }
    public char getZeroDigit() { return '0'; }
    public char getDecimalSeparator() { return '.'; }
    public char getGroupingSeparator() { return ','; }
    public char getPatternSeparator() { return ';'; }
    public String getPercent() { return "%"; }
    public String getPerMill() { return "‰"; }
    public String getMonetaryDecimalSeparator() { return "."; }
    public String getMonetaryGroupSeparator() { return ","; }
    public String getMinusSign() { return "-"; }
    public String getExponentSeparator() { return "E"; }
    public String getInfinity() { return "∞"; }
    public String getNaN() { return "NaN"; }
    public String getNumberPattern() { return "#,##0.###"; }
    public String getCurrencyPattern() { return "¤#,##0.00"; }
    public String getPercentPattern() { return "#,##0%"; }
}
