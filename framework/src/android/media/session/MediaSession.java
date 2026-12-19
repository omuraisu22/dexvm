package android.media.session;

import android.media.MediaDescription;
import android.media.MediaMetadata;
import android.os.Bundle;
import java.util.List;

/** 音楽・動画の再生の窓口（ロック画面の操作など）。DexVM では中身を覚えるだけ */
public final class MediaSession {
    public static final int FLAG_HANDLES_MEDIA_BUTTONS = 1, FLAG_HANDLES_TRANSPORT_CONTROLS = 2;
    final Token token = new Token(this);
    private boolean active;
    Callback callback;
    MediaMetadata metadata;
    PlaybackState state;
    List<QueueItem> queue;
    Bundle extras;
    public MediaSession(android.content.Context c, String tag) {}
    public MediaSession(android.content.Context c, String tag, Bundle info) {}
    public Token getSessionToken() { return token; }
    public MediaController getController() { return new MediaController(null, token); }
    public void setActive(boolean a) { active = a; }
    public boolean isActive() { return active; }
    public void release() { active = false; }
    public void setFlags(int f) {}
    public void setCallback(Callback c) { callback = c; }
    public void setCallback(Callback c, android.os.Handler h) { callback = c; }
    public void setMediaButtonReceiver(android.app.PendingIntent p) {}
    public void setSessionActivity(android.app.PendingIntent p) {}
    public void setMetadata(MediaMetadata m) { metadata = m; }
    public void setPlaybackState(PlaybackState s) { state = s; }
    public void setQueue(List<QueueItem> q) { queue = q; }
    public void setQueueTitle(CharSequence t) {}
    public void setExtras(Bundle b) { extras = b; }
    public void setRatingType(int t) {}
    public void setPlaybackToLocal(android.media.AudioAttributes a) {}
    public void sendSessionEvent(String e, Bundle b) {}
    public MediaSessionManager.RemoteUserInfo getCurrentControllerInfo() {
        return new MediaSessionManager.RemoteUserInfo("android.media.session.MediaController", 0, 0);
    }
    public static final class Token implements android.os.Parcelable {
        final MediaSession s;
        Token(MediaSession s) { this.s = s; }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
    }
    public static final class QueueItem implements android.os.Parcelable {
        public static final int UNKNOWN_ID = -1;
        private final MediaDescription d; private final long id;
        public QueueItem(MediaDescription d, long id) { this.d = d; this.id = id; }
        public MediaDescription getDescription() { return d; }
        public long getQueueId() { return id; }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
        public static final Creator<QueueItem> CREATOR = new Creator<QueueItem>() {
            public QueueItem createFromParcel(android.os.Parcel p) { return null; }
            public QueueItem[] newArray(int n) { return new QueueItem[n]; }
        };
    }
    public abstract static class Callback {
        public Callback() {}
        public void onCommand(String c, Bundle b, android.os.ResultReceiver r) {}
        public boolean onMediaButtonEvent(android.content.Intent i) { return false; }
        public void onPrepare() {}
        public void onPrepareFromMediaId(String id, Bundle b) {}
        public void onPrepareFromSearch(String q, Bundle b) {}
        public void onPrepareFromUri(android.net.Uri u, Bundle b) {}
        public void onPlay() {}
        public void onPlayFromMediaId(String id, Bundle b) {}
        public void onPlayFromSearch(String q, Bundle b) {}
        public void onPlayFromUri(android.net.Uri u, Bundle b) {}
        public void onSkipToQueueItem(long id) {}
        public void onPause() {}
        public void onStop() {}
        public void onSkipToNext() {}
        public void onSkipToPrevious() {}
        public void onFastForward() {}
        public void onRewind() {}
        public void onSeekTo(long p) {}
        public void onSetRating(android.media.Rating r) {}
        public void onSetPlaybackSpeed(float s) {}
        public void onCustomAction(String a, Bundle b) {}
    }
}
