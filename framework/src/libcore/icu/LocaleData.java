package libcore.icu;

import java.util.HashMap;
import java.util.Locale;

/** DexVM: ICU の代わり。月・曜日の名前などを日本語と英語だけ持つ */
public final class LocaleData {
    public static final Locale LOCALE_EN_US_POSIX = new Locale("en", "US", "POSIX");
    public static final long USE_REAL_ROOT_LOCALE = 229754224L;
    private static final HashMap<String, LocaleData> localeDataCache = new HashMap<>();

    public Integer firstDayOfWeek = 1;
    public Integer minimalDaysInFirstWeek = 1;
    public String[] amPm;
    public String[] eras;
    public String[] longMonthNames, shortMonthNames, tinyMonthNames;
    public String[] longStandAloneMonthNames, shortStandAloneMonthNames, tinyStandAloneMonthNames;
    public String[] longWeekdayNames, shortWeekdayNames, tinyWeekdayNames;
    public String[] longStandAloneWeekdayNames, shortStandAloneWeekdayNames, tinyStandAloneWeekdayNames;
    public String today, tomorrow, yesterday;
    public String timeFormat_hm, timeFormat_Hm;
    public char zeroDigit = '0';

    private LocaleData() {}

    public static Locale mapInvalidAndNullLocales(Locale l) {
        if (l == null) return Locale.getDefault();
        if ("und".equals(l.toLanguageTag())) return Locale.ROOT;
        return l;
    }
    public static Locale getCompatibleLocaleForBug159514442(Locale l) { return l; }

    public static LocaleData get(Locale locale) {
        locale = mapInvalidAndNullLocales(locale);
        String key = locale.getLanguage();
        synchronized (localeDataCache) {
            LocaleData d = localeDataCache.get(key);
            if (d == null) { d = initLocaleData(locale); localeDataCache.put(key, d); }
            return d;
        }
    }

    private static String[] wd(String... s) {
        String[] r = new String[8]; r[0] = "";
        System.arraycopy(s, 0, r, 1, 7);
        return r;
    }

    private static LocaleData initLocaleData(Locale locale) {
        LocaleData d = new LocaleData();
        if ("ja".equals(locale.getLanguage())) {
            d.amPm = new String[] { "午前", "午後" };
            d.eras = new String[] { "紀元前", "西暦" };
            String[] m = new String[12], t = new String[12];
            for (int i = 0; i < 12; i++) { m[i] = (i + 1) + "月"; t[i] = String.valueOf(i + 1); }
            d.longMonthNames = d.shortMonthNames = d.longStandAloneMonthNames = d.shortStandAloneMonthNames = m;
            d.tinyMonthNames = d.tinyStandAloneMonthNames = t;
            d.longWeekdayNames = d.longStandAloneWeekdayNames = wd("日曜日", "月曜日", "火曜日", "水曜日", "木曜日", "金曜日", "土曜日");
            d.shortWeekdayNames = d.shortStandAloneWeekdayNames = d.tinyWeekdayNames = d.tinyStandAloneWeekdayNames =
                wd("日", "月", "火", "水", "木", "金", "土");
            d.today = "今日"; d.tomorrow = "明日"; d.yesterday = "昨日";
            d.timeFormat_hm = "aK:mm"; d.timeFormat_Hm = "H:mm";
        } else {
            d.amPm = new String[] { "AM", "PM" };
            d.eras = new String[] { "BC", "AD" };
            d.longMonthNames = d.longStandAloneMonthNames = new String[] { "January", "February", "March", "April", "May", "June",
                "July", "August", "September", "October", "November", "December" };
            d.shortMonthNames = d.shortStandAloneMonthNames = new String[] { "Jan", "Feb", "Mar", "Apr", "May", "Jun",
                "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };
            d.tinyMonthNames = d.tinyStandAloneMonthNames = new String[] { "J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D" };
            d.longWeekdayNames = d.longStandAloneWeekdayNames = wd("Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday");
            d.shortWeekdayNames = d.shortStandAloneWeekdayNames = wd("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat");
            d.tinyWeekdayNames = d.tinyStandAloneWeekdayNames = wd("S", "M", "T", "W", "T", "F", "S");
            d.today = "Today"; d.tomorrow = "Tomorrow"; d.yesterday = "Yesterday";
            d.timeFormat_hm = "h:mm a"; d.timeFormat_Hm = "HH:mm";
        }
        return d;
    }

    public String toString() { return "LocaleData[" + amPm[0] + "]"; }
}
