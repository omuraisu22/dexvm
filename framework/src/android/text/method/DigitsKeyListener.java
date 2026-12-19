package android.text.method;
public class DigitsKeyListener extends NumberKeyListener {
    private final char[] accepted;
    private final boolean sign, decimal;
    public DigitsKeyListener() { this(false, false); }
    public DigitsKeyListener(boolean sign, boolean decimal) { this.sign = sign; this.decimal = decimal; accepted = ("0123456789" + (sign ? "-+" : "") + (decimal ? "." : "")).toCharArray(); }
    public DigitsKeyListener(java.util.Locale l) { this(false, false); }
    private DigitsKeyListener(String chars) { sign = false; decimal = false; accepted = chars.toCharArray(); }
    public static DigitsKeyListener getInstance() { return new DigitsKeyListener(); }
    public static DigitsKeyListener getInstance(boolean s, boolean d) { return new DigitsKeyListener(s, d); }
    public static DigitsKeyListener getInstance(String chars) { return new DigitsKeyListener(chars); }
    public static DigitsKeyListener getInstance(java.util.Locale l) { return new DigitsKeyListener(); }
    public static DigitsKeyListener getInstance(java.util.Locale l, boolean s, boolean d) { return new DigitsKeyListener(s, d); }
    protected char[] getAcceptedChars() { return accepted; }
    public int getInputType() { return 2 | (sign ? 0x1000 : 0) | (decimal ? 0x2000 : 0); }
}
