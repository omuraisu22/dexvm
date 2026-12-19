package android.os;

/** 端末の情報。DexVM は「Android 9（API 28）の、DexVM という端末」と答える（新しい API ほど要る部品が増えるので控えめに） */
public class Build {
    public static final String UNKNOWN = "unknown";
    public static final String BOARD = "dexvm";
    public static final String BOOTLOADER = UNKNOWN;
    public static final String BRAND = "DexVM";
    public static final String DEVICE = "dexvm";
    public static final String DISPLAY = "DexVM";
    public static final String FINGERPRINT = "DexVM/dexvm/dexvm:9/DEXVM/1:user/release-keys";
    public static final String HARDWARE = "dexvm";
    public static final String HOST = "dexvm";
    public static final String ID = "DEXVM";
    public static final String MANUFACTURER = "DexVM";
    public static final String MODEL = "DexVM";
    public static final String PRODUCT = "dexvm";
    public static final String RADIO = UNKNOWN;
    public static final String SERIAL = UNKNOWN;
    public static final String TAGS = "release-keys";
    public static final String TYPE = "user";
    public static final String USER = "dexvm";
    public static final long TIME = 0L;
    public static final String CPU_ABI = "arm64-v8a";
    public static final String CPU_ABI2 = "";
    public static final String[] SUPPORTED_ABIS = {"arm64-v8a"};
    public static final String[] SUPPORTED_32_BIT_ABIS = {};
    public static final String[] SUPPORTED_64_BIT_ABIS = {"arm64-v8a"};
    public static String getSerial() { return UNKNOWN; }
    public static String getRadioVersion() { return null; }

    public static class VERSION {
        public static final int SDK_INT = 29;
        public static final String RELEASE = "10";
        public static final String RELEASE_OR_CODENAME = "9";
        public static final String CODENAME = "REL";
        public static final String INCREMENTAL = "1";
        public static final String SDK = "28";
        public static final int PREVIEW_SDK_INT = 0;
        public static final String SECURITY_PATCH = "2026-12-01";
        public static final String BASE_OS = "";
    }

    public static class VERSION_CODES {
        public static final int CUR_DEVELOPMENT = 10000;
        public static final int BASE = 1, BASE_1_1 = 2, CUPCAKE = 3, DONUT = 4, ECLAIR = 5, ECLAIR_0_1 = 6, ECLAIR_MR1 = 7, FROYO = 8,
            GINGERBREAD = 9, GINGERBREAD_MR1 = 10, HONEYCOMB = 11, HONEYCOMB_MR1 = 12, HONEYCOMB_MR2 = 13, ICE_CREAM_SANDWICH = 14,
            ICE_CREAM_SANDWICH_MR1 = 15, JELLY_BEAN = 16, JELLY_BEAN_MR1 = 17, JELLY_BEAN_MR2 = 18, KITKAT = 19, KITKAT_WATCH = 20,
            LOLLIPOP = 21, LOLLIPOP_MR1 = 22, M = 23, N = 24, N_MR1 = 25, O = 26, O_MR1 = 27, P = 28, Q = 29, R = 30, S = 31, S_V2 = 32,
            TIRAMISU = 33, UPSIDE_DOWN_CAKE = 34, VANILLA_ICE_CREAM = 35, BAKLAVA = 36;
    }
}
