package android.service.media;

import android.content.Intent;
import android.os.Bundle;
import android.os.IBinder;

/** DexVM 版。ほかのアプリ（車・時計など）からの接続は無いので、形だけ */
public abstract class MediaBrowserService extends android.app.Service {
    public static final String SERVICE_INTERFACE = "android.media.browse.MediaBrowserService";
    private android.media.session.MediaSession.Token token;
    public MediaBrowserService() {}
    public void onCreate() {}
    public IBinder onBind(Intent i) { return null; }
    public abstract BrowserRoot onGetRoot(String pkg, int uid, Bundle hints);
    public abstract void onLoadChildren(String parentId, Result<java.util.List<android.media.browse.MediaBrowser.MediaItem>> r);
    public void onLoadChildren(String parentId, Result<java.util.List<android.media.browse.MediaBrowser.MediaItem>> r, Bundle o) { onLoadChildren(parentId, r); }
    public void onLoadItem(String id, Result<android.media.browse.MediaBrowser.MediaItem> r) { r.sendResult(null); }
    public void onSearch(String q, Bundle e, Result<java.util.List<android.media.browse.MediaBrowser.MediaItem>> r) { r.sendResult(null); }
    public void setSessionToken(android.media.session.MediaSession.Token t) { token = t; }
    public android.media.session.MediaSession.Token getSessionToken() { return token; }
    public final Bundle getBrowserRootHints() { return null; }
    public final android.media.session.MediaSessionManager.RemoteUserInfo getCurrentBrowserInfo() { return null; }
    public void notifyChildrenChanged(String id) {}
    public void notifyChildrenChanged(String id, Bundle o) {}

    public static final class BrowserRoot {
        public static final String EXTRA_RECENT = "android.service.media.extra.RECENT", EXTRA_OFFLINE = "android.service.media.extra.OFFLINE",
            EXTRA_SUGGESTED = "android.service.media.extra.SUGGESTED";
        private final String id; private final Bundle extras;
        public BrowserRoot(String id, Bundle extras) { this.id = id; this.extras = extras; }
        public String getRootId() { return id; }
        public Bundle getExtras() { return extras; }
    }
    public static class Result<T> {
        private boolean sent, detached;
        Result() {}
        public void sendResult(T r) { sent = true; }
        public void detach() { detached = true; }
    }
}
