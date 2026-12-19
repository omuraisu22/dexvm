package dexvm.sys;

import android.content.ComponentName;
import android.media.session.ISession;
import android.media.session.ISessionCallback;
import android.media.session.ISessionManager;
import android.media.session.MediaSession;
import android.os.Bundle;
import java.util.ArrayList;
import java.util.List;

/**
 * 本物の MediaSessionService の代わり。アプリが作るメディアのセッション（再生中の曲の情報など）を覚えるだけ。
 * 通知の操作ボタンやロック画面は無いので、外から操作されることは無い。
 */
public abstract class MediaSessionService extends MediaSessionServiceDefaults {
    final ArrayList<MediaSessionRecord> sessions = new ArrayList<>();

    @Override public ISession createSession(String pkg, String tag, ISessionCallback cb, String unused, Bundle info, int userId) {
        MediaSessionRecord r = (MediaSessionRecord) Sys.make("dexvm.sys.MediaSessionRecord");
        r.init(this, pkg, tag, cb, info);
        sessions.add(r);
        return r;
    }
    @Override public List<MediaSession.Token> getSessions(ComponentName c, int userId, String pkg) { return new ArrayList<>(); }
    @Override public boolean isTrusted(String pkg, int pid, int uid) { return false; }
    @Override public boolean isGlobalPriorityActive() { return false; }
    @Override public int getSessionPolicies(MediaSession.Token t) { return 0; }
    @Override public void setSessionPolicies(MediaSession.Token t, int p) {}
    @Override public boolean hasCustomMediaKeyDispatcher(String n) { return false; }
    @Override public boolean hasCustomMediaSessionPolicyProvider(String n) { return false; }
    @Override public void addSessionsListener(android.media.session.IActiveSessionsListener l, ComponentName c, int userId, String pkg) {}
    @Override public void removeSessionsListener(android.media.session.IActiveSessionsListener l) {}
    @Override public void addSession2TokensListener(android.media.session.ISession2TokensListener l, int userId) {}
    @Override public void removeSession2TokensListener(android.media.session.ISession2TokensListener l) {}

    // --- step53: 音量ボタン相当の頼みは、音の係にそのまま回す
    @Override public void dispatchAdjustVolume(String pkg, String opPkg, int suggestedStream, int direction, int flags) {
        try {
            AudioService a = (AudioService) ServiceManager.INSTANCE.getService("audio");
            if (a != null) a.adjustSuggestedStreamVolume(direction, suggestedStream, flags);
        } catch (Exception e) { }
    }
    // メディアのボタン（再生・一時停止など）を受け取るのは、一番新しく動き出したセッション
    private MediaSessionRecord keySession() {
        synchronized (sessions) {
            for (int i = sessions.size() - 1; i >= 0; i--) if (sessions.get(i).active) return sessions.get(i);
        }
        return null;
    }
    @Override public android.media.session.MediaSession.Token getMediaKeyEventSession(String pkg) {
        MediaSessionRecord r = keySession();
        return r == null ? null : new android.media.session.MediaSession.Token(android.os.Process.myUid(), r.controller);
    }
    @Override public String getMediaKeyEventSessionPackageName(String pkg) {
        MediaSessionRecord r = keySession();
        return r == null ? "" : r.pkg;
    }
    @Override public void addOnMediaKeyEventSessionChangedListener(android.media.session.IOnMediaKeyEventSessionChangedListener l, String pkg) {
        if (l == null) return;
        MediaSessionRecord r = keySession();
        try { l.onMediaKeyEventSessionChanged(r == null ? "" : r.pkg, getMediaKeyEventSession(pkg)); } catch (Exception e) { }
    }
    @Override public void removeOnMediaKeyEventSessionChangedListener(android.media.session.IOnMediaKeyEventSessionChangedListener l) {}
    // ---------------- step56k: アプリが送る「メディアのボタン」「音量のボタン」 ----------------
    @Override public void dispatchMediaKeyEvent(String pkg, boolean asSystemService, android.view.KeyEvent e, boolean needWakeLock) {
        if (e == null || !android.view.KeyEvent.isMediaSessionKey(e.getKeyCode())) { Sys.log("メディアのボタンではないので無視: " + e); return; }
        MediaSessionRecord r = keySession();
        if (r != null) r.controller.sendMediaButton(pkg, e);
    }
    @Override public boolean dispatchMediaKeyEventToSessionAsSystemService(String pkg, android.view.KeyEvent e, android.media.session.MediaSession.Token t) {
        MediaSessionRecord r = byToken56k(t);
        return r != null && r.controller.sendMediaButton(pkg, e);
    }
    @Override public void dispatchVolumeKeyEvent(String pkg, String opPkg, boolean asSystemService, android.view.KeyEvent e, int stream, boolean musicOnly) {
        int dir = volumeDir56k(e);
        if (dir != 0) dispatchAdjustVolume(pkg, opPkg, stream, dir, android.media.AudioManager.FLAG_SHOW_UI);
    }
    @Override public void dispatchVolumeKeyEventToSessionAsSystemService(String pkg, String opPkg, android.view.KeyEvent e, android.media.session.MediaSession.Token t) {
        int dir = volumeDir56k(e);
        if (dir != 0) dispatchAdjustVolume(pkg, opPkg, android.media.AudioManager.USE_DEFAULT_STREAM_TYPE, dir, android.media.AudioManager.FLAG_SHOW_UI);
    }
    private static int volumeDir56k(android.view.KeyEvent e) {
        if (e == null || e.getAction() != android.view.KeyEvent.ACTION_DOWN) return 0;
        switch (e.getKeyCode()) {
            case android.view.KeyEvent.KEYCODE_VOLUME_UP: return android.media.AudioManager.ADJUST_RAISE;
            case android.view.KeyEvent.KEYCODE_VOLUME_DOWN: return android.media.AudioManager.ADJUST_LOWER;
            case android.view.KeyEvent.KEYCODE_VOLUME_MUTE: return android.media.AudioManager.ADJUST_TOGGLE_MUTE;
        }
        return 0;
    }
    private MediaSessionRecord byToken56k(android.media.session.MediaSession.Token t) {
        if (t == null) return null;
        synchronized (sessions) { for (MediaSessionRecord r : sessions) if (r.controller.asBinder() == t.getBinder().asBinder()) return r; }
        return null;
    }
}
