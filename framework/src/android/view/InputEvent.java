package android.view;
public abstract class InputEvent implements android.os.Parcelable {
    public abstract int getDeviceId();
    public abstract int getSource();
    public abstract long getEventTime();
    public InputDevice getDevice() { return null; }
    public boolean isFromSource(int s) { return (getSource() & s) == s; }
    public int describeContents() { return 0; }
}
