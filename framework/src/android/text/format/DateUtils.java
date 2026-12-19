package android.text.format;

/** 時間の文字（よく使うものだけ） */
public class DateUtils {
    public static final long SECOND_IN_MILLIS = 1000;
    public static final long MINUTE_IN_MILLIS = 60000;
    public static final long HOUR_IN_MILLIS = 3600000;
    public static final long DAY_IN_MILLIS = 86400000;
    public static final long WEEK_IN_MILLIS = 604800000;
    public static final long YEAR_IN_MILLIS = 31449600000L;
    public static final int FORMAT_SHOW_TIME = 1, FORMAT_SHOW_WEEKDAY = 2, FORMAT_SHOW_YEAR = 4, FORMAT_NO_YEAR = 8,
        FORMAT_SHOW_DATE = 16, FORMAT_NO_MONTH_DAY = 32, FORMAT_NO_NOON = 512, FORMAT_NO_MIDNIGHT = 2048,
        FORMAT_ABBREV_TIME = 16384, FORMAT_ABBREV_WEEKDAY = 32768, FORMAT_ABBREV_MONTH = 65536,
        FORMAT_NUMERIC_DATE = 131072, FORMAT_ABBREV_RELATIVE = 262144, FORMAT_ABBREV_ALL = 524288;

    public static String formatElapsedTime(long elapsedSeconds) { return formatElapsedTime(null, elapsedSeconds); }

    public static String formatElapsedTime(StringBuilder recycle, long elapsedSeconds) {
        if (elapsedSeconds < 0) elapsedSeconds = 0;
        long h = elapsedSeconds / 3600, m = (elapsedSeconds % 3600) / 60, s = elapsedSeconds % 60;
        StringBuilder sb = recycle != null ? recycle : new StringBuilder(8);
        sb.setLength(0);
        if (h > 0) { sb.append(h).append(':'); if (m < 10) sb.append('0'); }
        sb.append(m).append(':');
        if (s < 10) sb.append('0');
        sb.append(s);
        return sb.toString();
    }

    public static boolean isToday(long when) {
        long now = System.currentTimeMillis();
        return now / DAY_IN_MILLIS == when / DAY_IN_MILLIS;
    }

    public static CharSequence getRelativeTimeSpanString(long time) {
        return getRelativeTimeSpanString(time, System.currentTimeMillis(), MINUTE_IN_MILLIS);
    }

    public static CharSequence getRelativeTimeSpanString(long time, long now, long minResolution) {
        return getRelativeTimeSpanString(time, now, minResolution, 0);
    }

    public static CharSequence getRelativeTimeSpanString(long time, long now, long minResolution, int flags) {
        long d = Math.abs(now - time);
        boolean past = now >= time;
        long n; String u;
        if (d < MINUTE_IN_MILLIS && minResolution < MINUTE_IN_MILLIS) { n = d / SECOND_IN_MILLIS; u = "秒"; }
        else if (d < HOUR_IN_MILLIS && minResolution < HOUR_IN_MILLIS) { n = d / MINUTE_IN_MILLIS; u = "分"; }
        else if (d < DAY_IN_MILLIS && minResolution < DAY_IN_MILLIS) { n = d / HOUR_IN_MILLIS; u = "時間"; }
        else if (d < WEEK_IN_MILLIS && minResolution < WEEK_IN_MILLIS) { n = d / DAY_IN_MILLIS; u = "日"; }
        else { n = d / WEEK_IN_MILLIS; u = "週間"; }
        return n + u + (past ? "前" : "後");
    }

    public static String formatDateTime(android.content.Context c, long millis, int flags) {
        java.util.Calendar cal = java.util.Calendar.getInstance();
        cal.setTimeInMillis(millis);
        StringBuilder sb = new StringBuilder();
        boolean time = (flags & FORMAT_SHOW_TIME) != 0;
        boolean date = (flags & FORMAT_SHOW_DATE) != 0 || !time;
        if (date) {
            if ((flags & FORMAT_NO_YEAR) == 0) sb.append(cal.get(java.util.Calendar.YEAR)).append('/');
            sb.append(cal.get(java.util.Calendar.MONTH) + 1).append('/').append(cal.get(java.util.Calendar.DAY_OF_MONTH));
        }
        if (time) {
            if (sb.length() > 0) sb.append(' ');
            int mi = cal.get(java.util.Calendar.MINUTE);
            sb.append(cal.get(java.util.Calendar.HOUR_OF_DAY)).append(':').append(mi < 10 ? "0" : "").append(mi);
        }
        return sb.toString();
    }
}
