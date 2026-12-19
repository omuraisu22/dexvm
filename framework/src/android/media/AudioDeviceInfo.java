package android.media;
public final class AudioDeviceInfo {
    public static final int TYPE_UNKNOWN = 0, TYPE_BUILTIN_EARPIECE = 1, TYPE_BUILTIN_SPEAKER = 2, TYPE_WIRED_HEADSET = 3, TYPE_WIRED_HEADPHONES = 4,
        TYPE_BLUETOOTH_SCO = 7, TYPE_BLUETOOTH_A2DP = 8, TYPE_HDMI = 9, TYPE_USB_DEVICE = 11, TYPE_USB_HEADSET = 22, TYPE_HEARING_AID = 23, TYPE_BLE_HEADSET = 26, TYPE_BLE_SPEAKER = 27;
    public int getType() { return TYPE_BUILTIN_SPEAKER; }
    public int getId() { return 1; }
    public boolean isSink() { return true; }
    public boolean isSource() { return false; }
    public CharSequence getProductName() { return "DexVM"; }
    public int[] getSampleRates() { return new int[] { 48000 }; }
    public int[] getChannelCounts() { return new int[] { 2 }; }
    public int[] getEncodings() { return new int[0]; }
    public int[] getChannelMasks() { return new int[0]; }
}
