package android.media;

/** 音の出口の切り替え */
public interface AudioRouting {
    interface OnRoutingChangedListener { void onRoutingChanged(AudioRouting router); }
    boolean setPreferredDevice(AudioDeviceInfo d);
    AudioDeviceInfo getPreferredDevice();
    AudioDeviceInfo getRoutedDevice();
    void addOnRoutingChangedListener(OnRoutingChangedListener l, android.os.Handler h);
    void removeOnRoutingChangedListener(OnRoutingChangedListener l);
}
