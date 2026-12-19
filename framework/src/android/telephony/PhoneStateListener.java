package android.telephony;

public class PhoneStateListener {
    public static final int LISTEN_NONE = 0, LISTEN_SERVICE_STATE = 1, LISTEN_CALL_STATE = 32, LISTEN_DATA_CONNECTION_STATE = 64,
        LISTEN_DISPLAY_INFO_CHANGED = 0x00100000;
    public PhoneStateListener() {}
    public void onCallStateChanged(int state, String number) {}
    public void onDataConnectionStateChanged(int state) {}
    public void onDataConnectionStateChanged(int state, int networkType) {}
}
