package android.media.browse;

import android.content.ComponentName;
import android.content.Context;
import android.media.MediaDescription;
import android.os.Bundle;

/** DexVM 版。ほかのアプリのメディアにはつながらない（connect すると失敗を知らせる） */
public final class MediaBrowser {
    public static final String EXTRA_PAGE = "android.media.browse.extra.PAGE", EXTRA_PAGE_SIZE = "android.media.browse.extra.PAGE_SIZE";
    private final ConnectionCallback cb;
    public MediaBrowser(Context c, ComponentName n, ConnectionCallback cb, Bundle hints) { this.cb = cb; }
    public void connect() { if (cb != null) new android.os.Handler(android.os.Looper.getMainLooper()).post(cb::onConnectionFailed); }
    public void disconnect() {}
    public boolean isConnected() { return false; }
    public ComponentName getServiceComponent() { return null; }
    public String getRoot() { return null; }
    public Bundle getExtras() { return null; }
    public android.media.session.MediaSession.Token getSessionToken() { return null; }
    public void subscribe(String id, SubscriptionCallback c) {}
    public void subscribe(String id, Bundle o, SubscriptionCallback c) {}
    public void unsubscribe(String id) {}
    public void unsubscribe(String id, SubscriptionCallback c) {}
    public void getItem(String id, ItemCallback c) {}

    public static class ConnectionCallback {
        public ConnectionCallback() {}
        public void onConnected() {}
        public void onConnectionSuspended() {}
        public void onConnectionFailed() {}
    }
    public static abstract class SubscriptionCallback {
        public SubscriptionCallback() {}
        public void onChildrenLoaded(String id, java.util.List<MediaItem> c) {}
        public void onChildrenLoaded(String id, java.util.List<MediaItem> c, Bundle o) {}
        public void onError(String id) {}
        public void onError(String id, Bundle o) {}
    }
    public static abstract class ItemCallback {
        public ItemCallback() {}
        public void onItemLoaded(MediaItem i) {}
        public void onError(String id) {}
    }
    public static class MediaItem implements android.os.Parcelable {
        public static final int FLAG_BROWSABLE = 1, FLAG_PLAYABLE = 2;
        private final MediaDescription d; private final int flags;
        public MediaItem(MediaDescription d, int flags) { this.d = d; this.flags = flags; }
        public int getFlags() { return flags; }
        public boolean isBrowsable() { return (flags & 1) != 0; }
        public boolean isPlayable() { return (flags & 2) != 0; }
        public MediaDescription getDescription() { return d; }
        public String getMediaId() { return d == null ? null : d.getMediaId(); }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
        public static final Creator<MediaItem> CREATOR = new Creator<MediaItem>() {
            public MediaItem createFromParcel(android.os.Parcel p) { return new MediaItem(null, 0); }
            public MediaItem[] newArray(int n) { return new MediaItem[n]; }
        };
    }
}
