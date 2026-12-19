package android.media.session;

import android.media.MediaMetadata;
import android.os.Bundle;
import java.util.List;

/** 同じプロセスの MediaSession を直接見る */
public final class MediaController {
    private final MediaSession.Token t;
    public MediaController(android.content.Context c, MediaSession.Token t) { this.t = t; }
    private MediaSession s() { return t == null ? null : t.s; }
    public String getPackageName() { return ""; }
    public MediaSession.Token getSessionToken() { return t; }
    public MediaMetadata getMetadata() { MediaSession s = s(); return s == null ? null : s.metadata; }
    public PlaybackState getPlaybackState() { MediaSession s = s(); return s == null ? null : s.state; }
    public List<MediaSession.QueueItem> getQueue() { MediaSession s = s(); return s == null ? null : s.queue; }
    public Bundle getExtras() { MediaSession s = s(); return s == null ? null : s.extras; }
    public long getFlags() { return 0; }
    public void sendCommand(String c, Bundle b, android.os.ResultReceiver r) {
        MediaSession s = s(); if (s != null && s.callback != null) s.callback.onCommand(c, b, r);
    }
    public boolean dispatchMediaButtonEvent(android.view.KeyEvent e) { return false; }
    public void registerCallback(Callback c) {}
    public void registerCallback(Callback c, android.os.Handler h) {}
    public void unregisterCallback(Callback c) {}
    public TransportControls getTransportControls() { return new TransportControls(); }
    public abstract static class Callback { public Callback() {} }
    public final class TransportControls {
        TransportControls() {}
        private MediaSession.Callback cb() { MediaSession s = s(); return s == null ? null : s.callback; }
        public void play() { MediaSession.Callback c = cb(); if (c != null) c.onPlay(); }
        public void pause() { MediaSession.Callback c = cb(); if (c != null) c.onPause(); }
        public void stop() { MediaSession.Callback c = cb(); if (c != null) c.onStop(); }
        public void seekTo(long p) { MediaSession.Callback c = cb(); if (c != null) c.onSeekTo(p); }
        public void skipToNext() { MediaSession.Callback c = cb(); if (c != null) c.onSkipToNext(); }
        public void skipToPrevious() { MediaSession.Callback c = cb(); if (c != null) c.onSkipToPrevious(); }
    }
}
