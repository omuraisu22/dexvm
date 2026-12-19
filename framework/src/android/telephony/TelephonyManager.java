package android.telephony;

/** 電話の機能。iPad の DexVM には SIM も電話の電波も無い（Wi-Fi だけの端末と同じ答え） */
public class TelephonyManager {
    public static final int PHONE_TYPE_NONE = 0, PHONE_TYPE_GSM = 1, PHONE_TYPE_CDMA = 2, PHONE_TYPE_SIP = 3;
    public static final int NETWORK_TYPE_UNKNOWN = 0, NETWORK_TYPE_GPRS = 1, NETWORK_TYPE_EDGE = 2, NETWORK_TYPE_UMTS = 3,
        NETWORK_TYPE_CDMA = 4, NETWORK_TYPE_EVDO_0 = 5, NETWORK_TYPE_EVDO_A = 6, NETWORK_TYPE_1xRTT = 7, NETWORK_TYPE_HSDPA = 8,
        NETWORK_TYPE_HSUPA = 9, NETWORK_TYPE_HSPA = 10, NETWORK_TYPE_IDEN = 11, NETWORK_TYPE_EVDO_B = 12, NETWORK_TYPE_LTE = 13,
        NETWORK_TYPE_EHRPD = 14, NETWORK_TYPE_HSPAP = 15, NETWORK_TYPE_GSM = 16, NETWORK_TYPE_TD_SCDMA = 17, NETWORK_TYPE_IWLAN = 18,
        NETWORK_TYPE_NR = 20;
    public static final int SIM_STATE_UNKNOWN = 0, SIM_STATE_ABSENT = 1, SIM_STATE_READY = 5;
    public static final int DATA_DISCONNECTED = 0, DATA_CONNECTING = 1, DATA_CONNECTED = 2, DATA_SUSPENDED = 3;
    public static final int CALL_STATE_IDLE = 0, CALL_STATE_RINGING = 1, CALL_STATE_OFFHOOK = 2;
    public static final String ACTION_PHONE_STATE_CHANGED = "android.intent.action.PHONE_STATE";
    public static final String EXTRA_STATE = "state";

    public TelephonyManager() {}
    public int getPhoneType() { return PHONE_TYPE_NONE; }
    public int getPhoneCount() { return 0; }
    public int getActiveModemCount() { return 0; }
    public int getNetworkType() { return NETWORK_TYPE_UNKNOWN; }
    public int getDataNetworkType() { return NETWORK_TYPE_UNKNOWN; }
    public int getVoiceNetworkType() { return NETWORK_TYPE_UNKNOWN; }
    public int getSimState() { return SIM_STATE_ABSENT; }
    public int getSimState(int slot) { return SIM_STATE_ABSENT; }
    public int getDataState() { return DATA_DISCONNECTED; }
    public int getCallState() { return CALL_STATE_IDLE; }
    public String getNetworkCountryIso() { return ""; }
    public String getSimCountryIso() { return ""; }
    public String getNetworkOperator() { return ""; }
    public String getNetworkOperatorName() { return ""; }
    public String getSimOperator() { return ""; }
    public String getSimOperatorName() { return ""; }
    public String getLine1Number() { return null; }
    public String getDeviceId() { return null; }
    public String getSubscriberId() { return null; }
    public boolean isNetworkRoaming() { return false; }
    public boolean isVoiceCapable() { return false; }
    public boolean isSmsCapable() { return false; }
    public boolean isDataEnabled() { return false; }
    public boolean hasIccCard() { return false; }
    public TelephonyManager createForSubscriptionId(int id) { return this; }
    public void listen(PhoneStateListener l, int events) {}
}
