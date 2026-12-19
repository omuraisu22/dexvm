package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（MediaSessionService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class MediaSessionServiceDefaults extends android.media.session.ISessionManager.Stub {
    protected MediaSessionServiceDefaults() { super(); }
    @Override public void addOnMediaKeyEventDispatchedListener(android.media.session.IOnMediaKeyEventDispatchedListener p0) { throw DefHit.deny("MediaSessionService.addOnMediaKeyEventDispatchedListener", "android.permission.MEDIA_CONTENT_CONTROL"); }
    @Override public void expireTempEngagedSessions() { /* 本物と同じ答え */ }
    @Override public void registerRemoteSessionCallback(android.media.IRemoteSessionCallback p0) { throw DefHit.deny("MediaSessionService.registerRemoteSessionCallback", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void removeOnMediaKeyEventDispatchedListener(android.media.session.IOnMediaKeyEventDispatchedListener p0) { throw DefHit.deny("MediaSessionService.removeOnMediaKeyEventDispatchedListener", "android.permission.MEDIA_CONTENT_CONTROL"); }
    @Override public void removeSessionsListenerForPackage(android.media.session.IActiveSessionsListener p0) { /* 本物と同じ答え */ }
    @Override public void setCustomMediaKeyDispatcher(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void setCustomMediaSessionPolicyProvider(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void setOnMediaKeyListener(android.media.session.IOnMediaKeyListener p0) { throw DefHit.deny("MediaSessionService.setOnMediaKeyListener", "android.permission.SET_MEDIA_KEY_LISTENER"); }
    @Override public void setOnVolumeKeyLongPressListener(android.media.session.IOnVolumeKeyLongPressListener p0) { throw DefHit.deny("MediaSessionService.setOnVolumeKeyLongPressListener", "android.permission.SET_VOLUME_KEY_LONG_PRESS_LISTENER"); }
    @Override public void unregisterRemoteSessionCallback(android.media.IRemoteSessionCallback p0) { throw DefHit.deny("MediaSessionService.unregisterRemoteSessionCallback", "android.permission.STATUS_BAR_SERVICE"); }
}
