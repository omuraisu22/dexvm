package com.example.svc56k;

import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.util.Log;
import java.lang.reflect.Method;

public class MainActivity extends Activity {
    static final String T = "SVC56K";
    static void p(String k, Object v) { Log.i(T, k + " = " + v); }
    interface R { Object run() throws Throwable; }
    static void t(String k, R r) {
        try { p(k, r.run()); } catch (Throwable e) { Throwable c = e; while (c.getCause() != null && (c instanceof java.lang.reflect.InvocationTargetException || c instanceof RuntimeException && c.getCause() != c)) { if (c instanceof SecurityException || c instanceof IllegalArgumentException || c instanceof IllegalStateException) break; c = c.getCause(); } p(k, "EX " + c.getClass().getName() + ": " + c.getMessage()); }
    }
    static Object svc(String name, String iface) throws Throwable {
        Class<?> sm = Class.forName("android.os.ServiceManager");
        Object b = sm.getMethod("getService", String.class).invoke(null, name);
        return Class.forName(iface + "$Stub").getMethod("asInterface", android.os.IBinder.class).invoke(null, b);
    }
    static Method m(Object o, String n) { for (Method x : o.getClass().getMethods()) if (x.getName().equals(n)) return x; throw new RuntimeException("no method " + n); }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        final Context c = this;
        t("perm.ACCESS_NETWORK_STATE", () -> checkSelfPermission("android.permission.ACCESS_NETWORK_STATE") == PackageManager.PERMISSION_GRANTED);
        t("perm.INTERNET(undeclared)", () -> checkSelfPermission("android.permission.INTERNET") == PackageManager.PERMISSION_GRANTED);
        t("wakelock(undeclared)", () -> { android.os.PowerManager pm = (android.os.PowerManager) getSystemService(POWER_SERVICE); android.os.PowerManager.WakeLock w = pm.newWakeLock(1, "t:x"); w.acquire(); return "acquired " + w.isHeld(); });
        t("multicast", () -> { android.net.wifi.WifiManager wm = (android.net.wifi.WifiManager) getApplicationContext().getSystemService(WIFI_SERVICE); android.net.wifi.WifiManager.MulticastLock l = wm.createMulticastLock("t"); l.acquire(); boolean h = l.isHeld(); l.release(); return h + "/" + l.isHeld(); });
        t("pendingintent.cancelListener", () -> {
            android.app.PendingIntent pi = android.app.PendingIntent.getBroadcast(c, 7, new android.content.Intent("x.y.Z"), android.app.PendingIntent.FLAG_IMMUTABLE);
            final String[] got = { "not called" };
            Method add = android.app.PendingIntent.class.getMethod("addCancelListener", java.util.concurrent.Executor.class, Class.forName("android.app.PendingIntent$CancelListener"));
            Object l = java.lang.reflect.Proxy.newProxyInstance(getClassLoader(), new Class<?>[] { Class.forName("android.app.PendingIntent$CancelListener") }, (px, mm, a) -> { if (mm.getName().equals("onCanceled")) got[0] = "called"; return null; });
            Object ok = add.invoke(pi, (java.util.concurrent.Executor) Runnable::run, l);
            pi.cancel();
            Thread.sleep(200);
            return "registered=" + ok + " " + got[0];
        });
        t("geocoder.reverse", () -> {
            final Object[] r = { "no answer" };
            android.location.Geocoder g = new android.location.Geocoder(c);
            Class<?> gl = Class.forName("android.location.Geocoder$GeocodeListener");
            Object l = java.lang.reflect.Proxy.newProxyInstance(getClassLoader(), new Class<?>[] { gl }, (px, mm, a) -> { r[0] = mm.getName() + (a == null ? "" : " " + java.util.Arrays.toString(a)); return null; });
            android.location.Geocoder.class.getMethod("getFromLocation", double.class, double.class, int.class, gl).invoke(g, 35.0, 139.0, 1, l);
            Thread.sleep(300);
            return r[0];
        });
        t("location.flush", () -> {
            android.location.LocationManager lm = (android.location.LocationManager) getSystemService(LOCATION_SERVICE);
            final Object[] r = { "no answer" };
            android.location.LocationListener l = new android.location.LocationListener() {
                @Override public void onLocationChanged(android.location.Location x) {}
                @Override public void onFlushComplete(int code) { p("location.flush.result", "flush " + code); }
            };
            lm.requestLocationUpdates("network", 1000L, 0f, l, android.os.Looper.getMainLooper());
            lm.requestFlush("network", l, 42);
            return "asked";
        });
        t("storage.allocate.huge", () -> { android.os.storage.StorageManager sm = (android.os.storage.StorageManager) getSystemService(STORAGE_SERVICE); sm.allocateBytes(android.os.storage.StorageManager.UUID_DEFAULT, 1L << 50); return "allocated"; });
        t("storage.allocate.small", () -> { android.os.storage.StorageManager sm = (android.os.storage.StorageManager) getSystemService(STORAGE_SERVICE); sm.allocateBytes(android.os.storage.StorageManager.UUID_DEFAULT, 1L << 20); return "allocated"; });
        t("checksums", () -> {
            final Object[] r = { "no answer" };
            getPackageManager().requestChecksums(getPackageName(), false, 0x8 /*WHOLE_SHA256*/, PackageManager.TRUST_NONE, l -> {
                StringBuilder s = new StringBuilder();
                for (android.content.pm.ApkChecksum a : l) s.append(a.getType()).append(':').append(a.getValue().length).append(' ');
                r[0] = s.toString();
                p("checksums.result", r[0]);
            });
            return "asked";
        });
        t("windowContext", () -> { Context w = createWindowContext(2038, null); return w.getResources().getConfiguration().screenWidthDp > 0; });
        t("hidden.goToSleep", () -> { Object pm = svc("power", "android.os.IPowerManager"); m(pm, "goToSleep").invoke(pm, 0L, 0, 0); return "slept?"; });
        t("hidden.getUidFrozenState", () -> { Object am = svc("activity", "android.app.IActivityManager"); return java.util.Arrays.toString((int[]) m(am, "getUidFrozenState").invoke(am, (Object) new int[] { android.os.Process.myUid() })); });
        t("hidden.getTagForIntentSender", () -> {
            Object am = svc("activity", "android.app.IActivityManager");
            android.app.PendingIntent pi = android.app.PendingIntent.getBroadcast(c, 8, new android.content.Intent("a.b.TAG"), android.app.PendingIntent.FLAG_IMMUTABLE);
            Object target = android.app.PendingIntent.class.getMethod("getTarget").invoke(pi);
            return m(am, "getTagForIntentSender").invoke(am, target, "pre:");
        });
        t("hidden.isVrModePackageEnabled", () -> { Object am = svc("activity", "android.app.IActivityManager"); return m(am, "isVrModePackageEnabled").invoke(am, new android.content.ComponentName(c, MainActivity.class)); });
        t("hidden.getPackageSizeInfo", () -> { Object pm = svc("package", "android.content.pm.IPackageManager"); return m(pm, "getPackageSizeInfo").invoke(pm, getPackageName(), 0, null); });
        t("hidden.addPermission", () -> { Object pm = svc("package", "android.content.pm.IPackageManager"); android.content.pm.PermissionInfo pi = new android.content.pm.PermissionInfo(); pi.name = "com.example.svc56k.p.X"; return m(pm, "addPermission").invoke(pm, pi); });
        t("hidden.wifiApState", () -> { Object w = svc("wifi", "android.net.wifi.IWifiManager"); return m(w, "getWifiApEnabledState").invoke(w); });
        t("hidden.unregisterUiTestAutomation", () -> { Object a = svc("accessibility", "android.view.accessibility.IAccessibilityManager"); return m(a, "unregisterUiTestAutomationService").invoke(a, (Object) null); });
        t("hidden.svcmgr.getDeclaredInstances", () -> { Class<?> sm = Class.forName("android.os.ServiceManager"); return java.util.Arrays.toString((String[]) sm.getMethod("getDeclaredInstances", String.class).invoke(null, "android.hardware.light.ILights")); });
        t("media.key", () -> {
            final Object[] r = { "no answer" };
            android.media.session.MediaSession s = new android.media.session.MediaSession(c, "t");
            s.setCallback(new android.media.session.MediaSession.Callback() {
                @Override public boolean onMediaButtonEvent(android.content.Intent i) { android.view.KeyEvent k = i.getParcelableExtra(android.content.Intent.EXTRA_KEY_EVENT); r[0] = "button " + (k == null ? null : k.getKeyCode()); p("media.key.result", r[0]); return true; }
            });
            s.setActive(true);
            android.media.AudioManager am = (android.media.AudioManager) getSystemService(AUDIO_SERVICE);
            am.dispatchMediaKeyEvent(new android.view.KeyEvent(android.view.KeyEvent.ACTION_DOWN, android.view.KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE));
            return "sent";
        });
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> p("DONE", "1"), 2000);
    }
}
