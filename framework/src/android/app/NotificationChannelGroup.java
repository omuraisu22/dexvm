package android.app;

import java.util.ArrayList;
import java.util.List;

public final class NotificationChannelGroup implements android.os.Parcelable {
    private final String id; private CharSequence name; private String desc;
    final List<NotificationChannel> channels = new ArrayList<>();
    public NotificationChannelGroup(String id, CharSequence name) { this.id = id; this.name = name; }
    public String getId() { return id; }
    public CharSequence getName() { return name; }
    public String getDescription() { return desc; }
    public void setDescription(String d) { desc = d; }
    public List<NotificationChannel> getChannels() { return channels; }
    public boolean isBlocked() { return false; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
