package android.database;

import android.net.Uri;
import android.os.Handler;

public abstract class ContentObserver {
    private final Handler h;
    public ContentObserver(Handler h) { this.h = h; }
    public boolean deliverSelfNotifications() { return false; }
    public void onChange(boolean self) {}
    public void onChange(boolean self, Uri uri) { onChange(self); }
    public void onChange(boolean self, Uri uri, int flags) { onChange(self, uri); }
    public final void dispatchChange(boolean self) { dispatchChange(self, null); }
    public final void dispatchChange(final boolean self, final Uri uri) {
        if (h == null) onChange(self, uri);
        else h.post(new Runnable() { public void run() { onChange(self, uri); } });
    }
}
