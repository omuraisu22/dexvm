package android.media.session;
public final class MediaSessionManager {
    public MediaSessionManager() {}
    public java.util.List<MediaController> getActiveSessions(android.content.ComponentName c) { return new java.util.ArrayList<>(); }
    public void addOnActiveSessionsChangedListener(OnActiveSessionsChangedListener l, android.content.ComponentName c) {}
    public void addOnActiveSessionsChangedListener(OnActiveSessionsChangedListener l, android.content.ComponentName c, android.os.Handler h) {}
    public void removeOnActiveSessionsChangedListener(OnActiveSessionsChangedListener l) {}
    public boolean isTrustedForMediaControl(RemoteUserInfo u) { return false; }
    public interface OnActiveSessionsChangedListener { void onActiveSessionsChanged(java.util.List<MediaController> l); }
    public static final class RemoteUserInfo {
        private final String pkg; private final int pid, uid;
        public RemoteUserInfo(String pkg, int pid, int uid) { this.pkg = pkg; this.pid = pid; this.uid = uid; }
        public String getPackageName() { return pkg; }
        public int getPid() { return pid; }
        public int getUid() { return uid; }
        public boolean equals(Object o) {
            if (!(o instanceof RemoteUserInfo)) return false;
            RemoteUserInfo r = (RemoteUserInfo) o;
            return java.util.Objects.equals(pkg, r.pkg) && pid == r.pid && uid == r.uid;
        }
        public int hashCode() { return java.util.Objects.hash(pkg, pid, uid); }
    }
}
