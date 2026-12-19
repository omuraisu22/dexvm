package android.content;

import android.content.pm.ProviderInfo;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;

public abstract class ContentProvider implements ComponentCallbacks2 {
    private Context ctx;
    private String authority;
    public ContentProvider() {}
    public void attachInfo(Context c, ProviderInfo info) {
        if (ctx != null) return;
        ctx = c;
        if (info != null) authority = info.authority;
        onCreate();
    }
    public final Context getContext() { return ctx; }
    public final Context requireContext() { if (ctx == null) throw new IllegalStateException("Cannot find context from the provider."); return ctx; }
    public final String getCallingPackage() { return ctx == null ? null : ctx.getPackageName(); }
    protected final void setAuthorities(String a) { authority = a; }
    public final String getAuthority() { return authority; }
    public abstract boolean onCreate();
    public abstract Cursor query(Uri u, String[] proj, String sel, String[] args, String order);
    public Cursor query(Uri u, String[] proj, String sel, String[] args, String order, android.os.CancellationSignal cs) { return query(u, proj, sel, args, order); }
    public Cursor query(Uri u, String[] proj, Bundle q, android.os.CancellationSignal cs) { return query(u, proj, null, null, null, cs); }
    public abstract String getType(Uri u);
    public abstract Uri insert(Uri u, ContentValues v);
    public abstract int delete(Uri u, String sel, String[] args);
    public abstract int update(Uri u, ContentValues v, String sel, String[] args);
    public android.os.ParcelFileDescriptor openFile(Uri u, String mode) throws java.io.FileNotFoundException { throw new java.io.FileNotFoundException(String.valueOf(u)); }
    public Bundle call(String method, String arg, Bundle extras) { return null; }
    public Bundle call(String auth, String method, String arg, Bundle extras) { return call(method, arg, extras); }
    public void shutdown() {}
    public void onConfigurationChanged(android.content.res.Configuration c) {}
    public void onLowMemory() {}
    public void onTrimMemory(int l) {}
}
