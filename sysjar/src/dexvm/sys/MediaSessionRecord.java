package dexvm.sys;

import android.app.PendingIntent;
import android.content.ComponentName;
import android.media.AudioAttributes;
import android.media.MediaMetadata;
import android.media.session.ISessionCallback;
import android.media.session.ISessionController;
import android.media.session.ISessionControllerCallback;
import android.media.session.ISession;
import android.media.session.PlaybackState;
import android.os.Bundle;
import android.os.IBinder;
import java.util.ArrayList;

/** にせの MediaSessionService の中の 1 つのセッション。値は覚えて、登録された受け手に知らせる */
public abstract class MediaSessionRecord extends ISession.Stub {
    MediaSessionService owner;
    String pkg, tag;
    ISessionCallback callback;
    Bundle info, extras;
    long flags;
    boolean active;
    MediaMetadata metadata;
    PlaybackState state;
    CharSequence queueTitle;
    int ratingType;
    PendingIntent launch;
    AudioAttributes attrs = new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build();
    final ArrayList<ISessionControllerCallback> listeners = new ArrayList<>();
    MediaSessionController controller;

    void init(MediaSessionService owner, String pkg, String tag, ISessionCallback cb, Bundle info) {
        this.owner = owner; this.pkg = pkg; this.tag = tag; this.callback = cb; this.info = info;
        controller = (MediaSessionController) Sys.make("dexvm.sys.MediaSessionController");
        controller.rec = this;
    }

    @Override public ISessionController getController() { return controller; }
    @Override public void destroySession() {
        owner.sessions.remove(this);
        for (ISessionControllerCallback l : new ArrayList<>(listeners)) { try { l.onSessionDestroyed(); } catch (Throwable t) {} }
        listeners.clear();
    }
    @Override public void sendEvent(String event, Bundle data) {
        for (ISessionControllerCallback l : new ArrayList<>(listeners)) { try { l.onEvent(event, data); } catch (Throwable t) {} }
    }
    @Override public void setActive(boolean a) { active = a; }
    @Override public void setFlags(int f) { flags = f; }
    @Override public void setMediaButtonReceiver(PendingIntent pi) {}
    @Override public void setMediaButtonBroadcastReceiver(ComponentName c) {}
    @Override public void setLaunchPendingIntent(PendingIntent pi) { launch = pi; }
    @Override public void setMetadata(MediaMetadata m, long duration, String description) {
        metadata = m;
        for (ISessionControllerCallback l : new ArrayList<>(listeners)) { try { l.onMetadataChanged(m); } catch (Throwable t) {} }
    }
    @Override public void setPlaybackState(PlaybackState s) {
        state = s;
        for (ISessionControllerCallback l : new ArrayList<>(listeners)) { try { l.onPlaybackStateChanged(s); } catch (Throwable t) {} }
    }
    @Override public void resetQueue() {}
    @Override public IBinder getBinderForSetQueue() { return null; }
    @Override public void setQueueTitle(CharSequence t) { queueTitle = t; }
    @Override public void setExtras(Bundle e) { extras = e; }
    @Override public void setRatingType(int t) { ratingType = t; }
    @Override public void setPlaybackToLocal(AudioAttributes a) { if (a != null) attrs = a; }
    @Override public void setPlaybackToRemote(int control, int max, String id) {}
    @Override public void setCurrentVolume(int v) {}
}
