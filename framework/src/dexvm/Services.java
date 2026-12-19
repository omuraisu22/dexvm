package dexvm;

import android.app.Service;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import java.util.ArrayList;
import java.util.HashMap;

/** サービス（同じプロセス・同じスレッド）。startService・bindService の一生を本物の順番で */
public final class Services {
    private static final HashMap<String, Service> running = new HashMap<>();
    private static final HashMap<Service, IBinder> binders = new HashMap<>();
    private static final ArrayList<Object[]> conns = new ArrayList<>();  // {conn, service, component}
    private static final HashMap<Service, Boolean> started = new HashMap<>();
    private static int startId;
    private Services() {}

    private static Handler h() { return new Handler(Looper.getMainLooper()); }

    private static ComponentName comp(Context ctx, Intent in) {
        ComponentName c = in.getComponent();
        return c;
    }

    private static Service get(Context ctx, ComponentName c) throws Exception {
        Service s = running.get(c.getClassName());
        if (s != null) return s;
        Class<?> k = Class.forName(c.getClassName(), true, ctx.getClassLoader());
        s = (Service) k.newInstance();
        running.put(c.getClassName(), s);
        s.onCreate();
        return s;
    }

    public static ComponentName start(final Context ctx, final Intent in) {
        final ComponentName c = comp(ctx, in);
        if (c == null) return null;
        h().post(new Runnable() { public void run() {
            try {
                Service s = get(ctx, c);
                started.put(s, true);
                s.onStartCommand(in, 0, ++startId);
            } catch (Exception e) { android.util.Log.e("DexVM", "サービスを始められません: " + c.getClassName(), e); }
        } });
        return c;
    }

    public static boolean bind(final Context ctx, final Intent in, final ServiceConnection conn, int flags) {
        final ComponentName c = comp(ctx, in);
        if (c == null || conn == null) return false;
        h().post(new Runnable() { public void run() {
            try {
                Service s = get(ctx, c);
                IBinder b = binders.get(s);
                if (b == null && !binders.containsKey(s)) { b = s.onBind(in); binders.put(s, b); }
                conns.add(new Object[] { conn, s, c });
                if (b != null) conn.onServiceConnected(c, b); else conn.onNullBinding(c);
            } catch (Exception e) { android.util.Log.e("DexVM", "サービスにつなげません: " + c.getClassName(), e); e.printStackTrace(); }
        } });
        return true;
    }

    public static void unbind(ServiceConnection conn) {
        for (int i = conns.size() - 1; i >= 0; i--) {
            Object[] e = conns.get(i);
            if (e[0] != conn) continue;
            conns.remove(i);
            Service s = (Service) e[1];
            if (!stillBound(s)) { s.onUnbind(null); binders.remove(s); if (!Boolean.TRUE.equals(started.get(s))) destroy(s); }
        }
    }

    public static boolean stop(Context ctx, Intent in) {
        ComponentName c = comp(ctx, in);
        Service s = c == null ? null : running.get(c.getClassName());
        if (s == null) return false;
        stop(s);
        return true;
    }

    public static void stop(Service s) {
        started.remove(s);
        if (!stillBound(s)) destroy(s);
    }

    private static boolean stillBound(Service s) {
        for (Object[] e : conns) if (e[1] == s) return true;
        return false;
    }

    private static void destroy(Service s) {
        if (!running.containsValue(s)) return;
        running.values().remove(s);
        binders.remove(s);
        s.onDestroy();
    }
}
