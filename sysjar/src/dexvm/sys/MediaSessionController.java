package dexvm.sys;

import android.app.PendingIntent;
import android.content.pm.ParceledListSlice;
import android.media.MediaMetadata;
import android.media.session.ISessionController;
import android.media.session.ISessionControllerCallback;
import android.media.session.MediaController;
import android.media.session.PlaybackState;
import android.os.Bundle;
import android.view.KeyEvent;

/** セッションを外から見る窓口（同じアプリの MediaController から使われる） */
public abstract class MediaSessionController extends ISessionController.Stub {
    MediaSessionRecord rec;
    @Override public void registerCallback(String pkg, ISessionControllerCallback cb) { rec.listeners.add(cb); }
    @Override public void unregisterCallback(ISessionControllerCallback cb) {
        for (int i = rec.listeners.size() - 1; i >= 0; i--) if (rec.listeners.get(i).asBinder() == cb.asBinder()) rec.listeners.remove(i);
    }
    @Override public String getPackageName() { return rec.pkg; }
    @Override public String getTag() { return rec.tag; }
    @Override public Bundle getSessionInfo() { return rec.info != null ? rec.info : new Bundle(); }
    @Override public PendingIntent getLaunchPendingIntent() { return rec.launch; }
    @Override public long getFlags() { return rec.flags; }
    @Override public MediaController.PlaybackInfo getVolumeAttributes() {
        return new MediaController.PlaybackInfo(MediaController.PlaybackInfo.PLAYBACK_TYPE_LOCAL, 0, 15, 8, rec.attrs, null);
    }
    @Override public MediaMetadata getMetadata() { return rec.metadata; }
    @Override public PlaybackState getPlaybackState() { return rec.state; }
    @Override public ParceledListSlice getQueue() { return null; }
    @Override public CharSequence getQueueTitle() { return rec.queueTitle; }
    @Override public Bundle getExtras() { return rec.extras; }
    @Override public int getRatingType() { return rec.ratingType; }
    // 操作（再生・一時停止など）は、本物と同じくセッションの持ち主の受け手（ISessionCallback）へそのまま渡す
    private int pid() { return android.os.Binder.getCallingPid(); }
    private int uid() { return android.os.Binder.getCallingUid(); }
    private android.media.session.ISessionCallback cb() { return rec.callback; }
    @Override public boolean sendMediaButton(String pkg, KeyEvent e) {
        if (cb() == null || e == null) return false;
        android.content.Intent i = new android.content.Intent(android.content.Intent.ACTION_MEDIA_BUTTON).putExtra(android.content.Intent.EXTRA_KEY_EVENT, e);
        try { cb().onMediaButtonFromController(pkg, pid(), uid(), i); return true; } catch (android.os.RemoteException x) { return false; }
    }
    @Override public void sendCommand(String pkg, String cmd, Bundle args, android.os.ResultReceiver r) { try { if (cb() != null) cb().onCommand(pkg, pid(), uid(), cmd, args, r); } catch (android.os.RemoteException x) {} }
    @Override public void adjustVolume(String pkg, String op, int dir, int flags) { try { if (cb() != null) cb().onAdjustVolume(pkg, pid(), uid(), dir); } catch (android.os.RemoteException x) {} }
    @Override public void setVolumeTo(String pkg, String op, int v, int flags) { try { if (cb() != null) cb().onSetVolumeTo(pkg, pid(), uid(), v); } catch (android.os.RemoteException x) {} }
    @Override public void prepare(String pkg) { try { if (cb() != null) cb().onPrepare(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void prepareFromMediaId(String pkg, String id, Bundle ex) { try { if (cb() != null) cb().onPrepareFromMediaId(pkg, pid(), uid(), id, ex); } catch (android.os.RemoteException x) {} }
    @Override public void prepareFromSearch(String pkg, String q, Bundle ex) { try { if (cb() != null) cb().onPrepareFromSearch(pkg, pid(), uid(), q, ex); } catch (android.os.RemoteException x) {} }
    @Override public void prepareFromUri(String pkg, android.net.Uri u, Bundle ex) { try { if (cb() != null) cb().onPrepareFromUri(pkg, pid(), uid(), u, ex); } catch (android.os.RemoteException x) {} }
    @Override public void play(String pkg) { try { if (cb() != null) cb().onPlay(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void playFromMediaId(String pkg, String id, Bundle ex) { try { if (cb() != null) cb().onPlayFromMediaId(pkg, pid(), uid(), id, ex); } catch (android.os.RemoteException x) {} }
    @Override public void playFromSearch(String pkg, String q, Bundle ex) { try { if (cb() != null) cb().onPlayFromSearch(pkg, pid(), uid(), q, ex); } catch (android.os.RemoteException x) {} }
    @Override public void playFromUri(String pkg, android.net.Uri u, Bundle ex) { try { if (cb() != null) cb().onPlayFromUri(pkg, pid(), uid(), u, ex); } catch (android.os.RemoteException x) {} }
    @Override public void skipToQueueItem(String pkg, long id) { try { if (cb() != null) cb().onSkipToTrack(pkg, pid(), uid(), id); } catch (android.os.RemoteException x) {} }
    @Override public void pause(String pkg) { try { if (cb() != null) cb().onPause(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void stop(String pkg) { try { if (cb() != null) cb().onStop(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void next(String pkg) { try { if (cb() != null) cb().onNext(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void previous(String pkg) { try { if (cb() != null) cb().onPrevious(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void fastForward(String pkg) { try { if (cb() != null) cb().onFastForward(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void rewind(String pkg) { try { if (cb() != null) cb().onRewind(pkg, pid(), uid()); } catch (android.os.RemoteException x) {} }
    @Override public void seekTo(String pkg, long pos) { try { if (cb() != null) cb().onSeekTo(pkg, pid(), uid(), pos); } catch (android.os.RemoteException x) {} }
    @Override public void rate(String pkg, android.media.Rating r) { try { if (cb() != null) cb().onRate(pkg, pid(), uid(), r); } catch (android.os.RemoteException x) {} }
    @Override public void setPlaybackSpeed(String pkg, float sp) { try { if (cb() != null) cb().onSetPlaybackSpeed(pkg, pid(), uid(), sp); } catch (android.os.RemoteException x) {} }
    @Override public void sendCustomAction(String pkg, String action, Bundle args) { try { if (cb() != null) cb().onCustomAction(pkg, pid(), uid(), action, args); } catch (android.os.RemoteException x) {} }
}
