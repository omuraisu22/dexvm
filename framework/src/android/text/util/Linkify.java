package android.text.util;

import android.text.Spannable;
import android.text.SpannableString;
import android.text.Spanned;
import android.text.style.URLSpan;
import android.util.Patterns;
import android.widget.TextView;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** DexVM 版。URL とメールにリンクを付ける（電話番号・地図は付けない） */
public class Linkify {
    public static final int WEB_URLS = 1, EMAIL_ADDRESSES = 2, PHONE_NUMBERS = 4, MAP_ADDRESSES = 8, ALL = 15;
    public interface MatchFilter { boolean acceptMatch(CharSequence s, int start, int end); }
    public interface TransformFilter { String transformUrl(Matcher match, String url); }
    public static final MatchFilter sUrlMatchFilter = (s, start, end) -> start == 0 || s.charAt(start - 1) != '@';
    public static final MatchFilter sPhoneNumberMatchFilter = (s, start, end) -> true;
    public static final TransformFilter sPhoneNumberTransformFilter = (m, url) -> Patterns.digitsAndPlusOnly(m);

    public static boolean addLinks(Spannable text, int mask) {
        boolean any = false;
        if ((mask & WEB_URLS) != 0) any |= add(text, Patterns.WEB_URL, new String[] { "http://", "https://", "rtsp://", "ftp://" }, sUrlMatchFilter, null);
        if ((mask & EMAIL_ADDRESSES) != 0) any |= add(text, Patterns.EMAIL_ADDRESS, new String[] { "mailto:" }, null, null);
        return any;
    }
    public static boolean addLinks(TextView view, int mask) {
        CharSequence t = view.getText();
        Spannable s = t instanceof Spannable ? (Spannable) t : new SpannableString(t);
        boolean any = addLinks(s, mask);
        if (any) view.setText(s);
        return any;
    }
    public static void addLinks(TextView view, Pattern p, String scheme) { addLinks(view, p, scheme, null, null); }
    public static void addLinks(TextView view, Pattern p, String scheme, MatchFilter mf, TransformFilter tf) {
        CharSequence t = view.getText();
        Spannable s = t instanceof Spannable ? (Spannable) t : new SpannableString(t);
        if (add(s, p, new String[] { scheme == null ? "" : scheme }, mf, tf)) view.setText(s);
    }
    public static boolean addLinks(Spannable s, Pattern p, String scheme) { return add(s, p, new String[] { scheme == null ? "" : scheme }, null, null); }
    public static boolean addLinks(Spannable s, Pattern p, String scheme, MatchFilter mf, TransformFilter tf) {
        return add(s, p, new String[] { scheme == null ? "" : scheme }, mf, tf);
    }
    public static boolean addLinks(Spannable s, Pattern p, String scheme, String[] schemes, MatchFilter mf, TransformFilter tf) {
        return add(s, p, schemes != null && schemes.length > 0 ? schemes : new String[] { scheme == null ? "" : scheme }, mf, tf);
    }
    private static boolean add(Spannable s, Pattern p, String[] schemes, MatchFilter mf, TransformFilter tf) {
        boolean any = false;
        Matcher m = p.matcher(s);
        while (m.find()) {
            int a = m.start(), b = m.end();
            if (mf != null && !mf.acceptMatch(s, a, b)) continue;
            String url = m.group(0);
            if (tf != null) url = tf.transformUrl(m, url);
            boolean has = false;
            for (String sc : schemes) if (url.regionMatches(true, 0, sc, 0, sc.length())) { has = true; break; }
            if (!has && schemes.length > 0) url = schemes[0] + url;
            s.setSpan(new URLSpan(url), a, b, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
            any = true;
        }
        return any;
    }
}
