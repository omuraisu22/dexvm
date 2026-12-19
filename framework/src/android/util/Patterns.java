package android.util;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** DexVM 版（AOSP より短い正規表現。ASCII の名前だけ） */
public class Patterns {
    private static final String LABEL = "[a-zA-Z0-9](?:[a-zA-Z0-9\\-]{0,61}[a-zA-Z0-9])?";
    private static final String HOST = "(?:" + LABEL + "\\.)+[a-zA-Z][a-zA-Z0-9\\-]{0,62}";
    public static final Pattern IP_ADDRESS = Pattern.compile(
        "((25[0-5]|2[0-4][0-9]|[0-1][0-9]{2}|[1-9][0-9]|[1-9])\\.(25[0-5]|2[0-4][0-9]|[0-1][0-9]{2}|[1-9][0-9]|[1-9]|0)\\."
        + "(25[0-5]|2[0-4][0-9]|[0-1][0-9]{2}|[1-9][0-9]|[1-9]|0)\\.(25[0-5]|2[0-4][0-9]|[0-1][0-9]{2}|[1-9][0-9]|[0-9]))");
    public static final Pattern DOMAIN_NAME = Pattern.compile("(" + HOST + "|" + IP_ADDRESS + ")");
    public static final Pattern WEB_URL = Pattern.compile(
        "(((?:(?i:http|https|rtsp|ftp)://(?:(?:[a-zA-Z0-9$\\-_.+!*'(),;?&=]|(?:%[a-fA-F0-9]{2})){1,64}(?::(?:[a-zA-Z0-9$\\-_.+!*'(),;?&=]|(?:%[a-fA-F0-9]{2})){1,25})?@)?)?"
        + "(?:" + DOMAIN_NAME + ")(?::\\d{1,5})?)(/(?:[a-zA-Z0-9;/?:@&=#~\\-.+!*'(),_$%]|(?:%[a-fA-F0-9]{2}))*)?(?:\\b|$))");
    public static final Pattern AUTOLINK_WEB_URL = WEB_URL;
    public static final Pattern EMAIL_ADDRESS = Pattern.compile(
        "[a-zA-Z0-9+._%\\-]{1,256}@[a-zA-Z0-9][a-zA-Z0-9\\-]{0,64}(\\.[a-zA-Z0-9][a-zA-Z0-9\\-]{0,25})+");
    public static final Pattern AUTOLINK_EMAIL_ADDRESS = EMAIL_ADDRESS;
    public static final Pattern PHONE = Pattern.compile("(\\+[0-9]+[\\- .]*)?(\\([0-9]+\\)[\\- .]*)?([0-9][0-9\\- .]+[0-9])");
    public static final Pattern TOP_LEVEL_DOMAIN = Pattern.compile("[a-zA-Z][a-zA-Z0-9\\-]{0,62}");
    public static final Pattern WEB_URL_WITH_PROTOCOL = WEB_URL;
    public static final Pattern WEB_URL_WITHOUT_PROTOCOL = WEB_URL;
    public static final String GOOD_IRI_CHAR = "a-zA-Z0-9";
    public static final String concatGroups(Matcher m) {
        StringBuilder b = new StringBuilder();
        for (int i = 1; i <= m.groupCount(); i++) { String s = m.group(i); if (s != null) b.append(s); }
        return b.toString();
    }
    public static final String digitsAndPlusOnly(Matcher m) {
        StringBuilder b = new StringBuilder(); String s = m.group();
        for (int i = 0; i < s.length(); i++) { char c = s.charAt(i); if (c == '+' || Character.isDigit(c)) b.append(c); }
        return b.toString();
    }
    private Patterns() {}
}
