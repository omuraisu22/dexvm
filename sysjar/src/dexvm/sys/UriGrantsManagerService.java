package dexvm.sys;

import android.app.IUriGrantsManager;
import android.content.UriPermission;
import android.content.pm.ParceledListSlice;
import android.net.Uri;
import java.util.ArrayList;
import java.util.LinkedHashMap;

/** 本物の UriGrantsManagerService（"uri_grants"）の代わり。アプリが「ずっと使う」と言った URI を覚えておく（DexVM では許可はいつも出す） */
public abstract class UriGrantsManagerService extends IUriGrantsManager.Stub {
    static final LinkedHashMap<Uri, Integer> persisted = new LinkedHashMap<>();
    @Override public void takePersistableUriPermission(Uri uri, int modeFlags, String toPackage, int userId) {
        synchronized (persisted) {
            Integer old = persisted.get(uri);
            persisted.put(uri, (old != null ? old : 0) | modeFlags);
        }
    }
    @Override public void releasePersistableUriPermission(Uri uri, int modeFlags, String toPackage, int userId) {
        synchronized (persisted) { persisted.remove(uri); }
    }
    @Override public ParceledListSlice getUriPermissions(String packageName, boolean incoming, boolean persistedOnly) {
        ArrayList<UriPermission> l = new ArrayList<>();
        synchronized (persisted) {
            for (java.util.Map.Entry<Uri, Integer> e : persisted.entrySet()) l.add(new UriPermission(e.getKey(), e.getValue(), System.currentTimeMillis()));
        }
        return new ParceledListSlice<>(l);
    }
    @Override public ParceledListSlice getGrantedUriPermissions(String packageName, int userId) { return getUriPermissions(packageName, true, false); }
    @Override public void clearGrantedUriPermissions(String packageName, int userId) { synchronized (persisted) { persisted.clear(); } }
    @Override public void grantUriPermissionFromOwner(android.os.IBinder token, int fromUid, String targetPkg, Uri uri, int modeFlags, int sourceUserId, int targetUserId) {}
    @Override public int checkGrantUriPermission_ignoreNonSystem(int callingUid, String targetPkg, Uri uri, int modeFlags, int userId) { return -1; }
}
