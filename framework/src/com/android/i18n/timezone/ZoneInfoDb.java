package com.android.i18n.timezone;

/** DexVM: タイムゾーンのデータベースは無い（"GMT+09:00" の形だけ使える） */
public final class ZoneInfoDb {
    private static final ZoneInfoDb INSTANCE = new ZoneInfoDb();
    public static ZoneInfoDb getInstance() { return INSTANCE; }
    public String[] getAvailableIDs() { return new String[] { "GMT", "UTC" }; }
    public String[] getAvailableIDs(int rawUtcOffset) { return rawUtcOffset == 0 ? getAvailableIDs() : new String[0]; }
    public ZoneInfoData makeZoneInfoData(String id) { return null; }
    public boolean hasTimeZone(String id) { return false; }
    public String getVersion() { return "dexvm"; }
}
