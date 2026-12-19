package dexvm.sys;

import android.content.IContentService;
import android.database.IContentObserver;
import android.net.Uri;
import java.util.ArrayList;

/**
 * 本物の ContentService の代わり。ContentResolver の「変わったら知らせて」（ContentObserver）を覚えて、notifyChange で知らせる。
 * 本物の ObserverNode と同じく、親の URI の変更は子を見ている人にも、notifyForDescendants なら子の変更も親を見ている人に。
 */
public abstract class ContentService extends ContentServiceDefaults {
    static final class Obs {
        final String uri; final boolean descendants; final IContentObserver observer; final int userId;
        Obs(String u, boolean d, IContentObserver o, int id) { uri = u; descendants = d; observer = o; userId = id; }
    }
    private final ArrayList<Obs> observers = new ArrayList<>();

    @Override public void registerContentObserver(Uri uri, boolean notifyForDescendants, IContentObserver observer, int userHandle, int targetSdkVersion) {
        if (uri == null || observer == null) return;
        synchronized (observers) { observers.add(new Obs(uri.toString(), notifyForDescendants, observer, userHandle)); }
    }
    @Override public void unregisterContentObserver(IContentObserver observer) {
        if (observer == null) return;
        synchronized (observers) { observers.removeIf(o -> o.observer.asBinder() == observer.asBinder()); }
    }
    @Override public void notifyChange(Uri[] uris, IContentObserver observer, boolean observerWantsSelfNotifications, int flags,
            int userHandle, int targetSdkVersion, String callingPackage) {
        if (uris == null) return;
        ArrayList<Obs> list;
        synchronized (observers) { list = new ArrayList<>(observers); }
        for (Obs o : list) {
            ArrayList<Uri> hit = new ArrayList<>();
            for (Uri u : uris) {
                String c = u.toString();
                if (c.equals(o.uri) || o.uri.startsWith(c + "/") || (o.descendants && c.startsWith(o.uri + "/"))) hit.add(u);
            }
            if (hit.isEmpty()) continue;
            boolean self = observer != null && o.observer.asBinder() == observer.asBinder();
            if (self && !observerWantsSelfNotifications) continue;
            try { o.observer.onChangeEtc(self, hit.toArray(new Uri[0]), flags, userHandle); } catch (Exception e) { Sys.log("ContentObserver: " + e); }
        }
    }

    // 同期（SyncAdapter）は無い。聞かれたら「同期しない」と答える
    @Override public boolean getMasterSyncAutomatically() { synchronized (sync) { return master; } }
    @Override public boolean getMasterSyncAutomaticallyAsUser(int u) { return getMasterSyncAutomatically(); }
    @Override public boolean getSyncAutomatically(android.accounts.Account a, String auth) { synchronized (sync) { Auth x = sync.get(key(a, auth)); return x != null && x.auto; } }
    @Override public boolean getSyncAutomaticallyAsUser(android.accounts.Account a, String auth, int u) { return getSyncAutomatically(a, auth); }
    @Override public int getIsSyncable(android.accounts.Account a, String auth) { synchronized (sync) { Auth x = sync.get(key(a, auth)); return x == null ? 0 : x.syncable; } }
    @Override public int getIsSyncableAsUser(android.accounts.Account a, String auth, int u) { return getIsSyncable(a, auth); }
    @Override public java.util.List getPeriodicSyncs(android.accounts.Account a, String auth, android.content.ComponentName c) {
        synchronized (sync) { Auth x = sync.get(key(a, auth)); return x == null ? new ArrayList() : new ArrayList(x.periodic); }
    }
    @Override public java.util.List getCurrentSyncs() { return new ArrayList(); }
    @Override public java.util.List getCurrentSyncsAsUser(int u) { return new ArrayList(); }
    @Override public android.content.SyncAdapterType[] getSyncAdapterTypes() { return new android.content.SyncAdapterType[0]; }
    @Override public android.content.SyncAdapterType[] getSyncAdapterTypesAsUser(int u) { return new android.content.SyncAdapterType[0]; }
    @Override public String[] getSyncAdapterPackagesForAuthorityAsUser(String auth, int u) { return new String[0]; }
    @Override public String getSyncAdapterPackageAsUser(String type, String auth, int u) { return null; }
    @Override public boolean isSyncActive(android.accounts.Account a, String auth, android.content.ComponentName c) { return false; }
    @Override public boolean isSyncPending(android.accounts.Account a, String auth, android.content.ComponentName c) { return false; }
    @Override public boolean isSyncPendingAsUser(android.accounts.Account a, String auth, android.content.ComponentName c, int u) { return false; }
    @Override public android.content.SyncStatusInfo getSyncStatus(android.accounts.Account a, String auth, android.content.ComponentName c) { return null; }
    @Override public android.content.SyncStatusInfo getSyncStatusAsUser(android.accounts.Account a, String auth, android.content.ComponentName c, int u) { return null; }
    @Override public android.os.Bundle getCache(String pkg, Uri key, int u) { return null; }

    // --- step53: 同期の係（SyncAdapter）を動かす仕組みもアカウントも無いので、同期の頼みは受け取って何もしない
    @Override public void syncAsUser(android.content.SyncRequest r, int userId, String pkg) {}
    @Override public void cancelSync(android.accounts.Account a, String authority, android.content.ComponentName c) {}

    // --- step56j: 同期の設定は覚えて、聞かれたらその値を答える（本物の SyncStorageEngine と同じ）。
    // 同期を実際に動かす係（SyncAdapter）は無いので、同期の頼み（requestSync・sync）は本物で係が無い時と同じく何も起きない
    static final class Auth { boolean auto; int syncable; final ArrayList<android.content.PeriodicSync> periodic = new ArrayList<>(); }
    private final java.util.HashMap<String, Auth> sync = new java.util.HashMap<>();
    private boolean master = false;
    private static String key(android.accounts.Account a, String auth) { return (a == null ? "" : a.type + "/" + a.name) + "|" + auth; }
    private Auth auth(android.accounts.Account a, String auth) {
        if (a == null) throw new IllegalArgumentException("Account must not be null");
        if (auth == null || auth.isEmpty()) throw new IllegalArgumentException("Authority must not be empty");
        Auth x = sync.get(key(a, auth));
        if (x == null) { x = new Auth(); x.syncable = -1; sync.put(key(a, auth), x); }
        return x;
    }
    @Override public void setSyncAutomatically(android.accounts.Account a, String authority, boolean on) { synchronized (sync) { auth(a, authority).auto = on; } }
    @Override public void setSyncAutomaticallyAsUser(android.accounts.Account a, String authority, boolean on, int u) { setSyncAutomatically(a, authority, on); }
    @Override public void setIsSyncable(android.accounts.Account a, String authority, int v) { synchronized (sync) { auth(a, authority).syncable = v > 0 ? 1 : v < 0 ? -1 : 0; } }
    @Override public void setIsSyncableAsUser(android.accounts.Account a, String authority, int v, int u) { setIsSyncable(a, authority, v); }
    @Override public void setMasterSyncAutomatically(boolean on) { synchronized (sync) { master = on; } }
    @Override public void setMasterSyncAutomaticallyAsUser(boolean on, int u) { setMasterSyncAutomatically(on); }
    @Override public void addPeriodicSync(android.accounts.Account a, String authority, android.os.Bundle extras, long pollSeconds) {
        if (extras == null) throw new IllegalArgumentException("Must specify extras.");
        synchronized (sync) {
            Auth x = auth(a, authority);
            x.periodic.removeIf(p -> android.content.PeriodicSync.syncExtrasEquals(p.extras, extras));
            x.periodic.add(new android.content.PeriodicSync(a, authority, new android.os.Bundle(extras), Math.max(pollSeconds, 3600)));
        }
    }
    @Override public void removePeriodicSync(android.accounts.Account a, String authority, android.os.Bundle extras) {
        if (extras == null) throw new IllegalArgumentException("Must specify extras.");
        synchronized (sync) { Auth x = sync.get(key(a, authority)); if (x != null) x.periodic.removeIf(p -> android.content.PeriodicSync.syncExtrasEquals(p.extras, extras)); }
    }
    @Override public void requestSync(android.accounts.Account a, String authority, android.os.Bundle extras, String pkg) {
        DefHit.once("ContentService.requestSync", "同期を頼まれたが、DexVM には同期の係が無いので何も起きません: " + authority);
    }
    @Override public void sync(android.content.SyncRequest r, String pkg) { requestSync(null, null, null, pkg); }
    @Override public void cancelSyncAsUser(android.accounts.Account a, String authority, android.content.ComponentName c, int u) {}
    @Override public void cancelRequest(android.content.SyncRequest r) {}
    // 同期の状態は変わらない（同期が動かない）ので、知らせることも無い
    @Override public void addStatusChangeListener(int mask, android.content.ISyncStatusObserver o) {}
    @Override public void removeStatusChangeListener(android.content.ISyncStatusObserver o) {}
}
