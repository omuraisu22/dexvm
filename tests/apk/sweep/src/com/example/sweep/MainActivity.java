package com.example.sweep;

import android.app.Activity;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.Process;
import android.util.Log;

import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.util.HashMap;

// 公開されている係のメソッドを、ありふれた引数で 1 つずつ呼ぶ（DexVM のどの中身が使われるかを調べる試験）
public class MainActivity extends Activity {
    static void log(String s) { Log.i("SW", s); }

    final HashMap<String, Object> objs = new HashMap<>();

    Object target(String cls) {
        if (objs.containsKey(cls)) return objs.get(cls);
        Object o = null;
        try {
            switch (cls) {
                case "android.media.AudioManager": o = getSystemService(Context.AUDIO_SERVICE); break;
                case "android.app.NotificationManager": o = getSystemService(Context.NOTIFICATION_SERVICE); break;
                case "android.app.ActivityManager": o = getSystemService(Context.ACTIVITY_SERVICE); break;
                case "android.view.WindowManager": case "android.view.ViewManager": o = getSystemService(Context.WINDOW_SERVICE); break;
                case "android.os.PowerManager": o = getSystemService(Context.POWER_SERVICE); break;
                case "android.net.ConnectivityManager": o = getSystemService(Context.CONNECTIVITY_SERVICE); break;
                case "android.net.wifi.WifiManager": o = getApplicationContext().getSystemService(Context.WIFI_SERVICE); break;
                case "android.hardware.display.DisplayManager": o = getSystemService(Context.DISPLAY_SERVICE); break;
                case "android.hardware.input.InputManager": o = getSystemService(Context.INPUT_SERVICE); break;
                case "android.os.UserManager": o = getSystemService(Context.USER_SERVICE); break;
                case "android.os.storage.StorageManager": o = getSystemService(Context.STORAGE_SERVICE); break;
                case "android.accounts.AccountManager": o = getSystemService(Context.ACCOUNT_SERVICE); break;
                case "android.app.AppOpsManager": o = getSystemService(Context.APP_OPS_SERVICE); break;
                case "android.location.LocationManager": o = getSystemService(Context.LOCATION_SERVICE); break;
                case "android.app.UiModeManager": o = getSystemService(Context.UI_MODE_SERVICE); break;
                case "android.media.session.MediaSessionManager": o = getSystemService(Context.MEDIA_SESSION_SERVICE); break;
                case "android.app.AlarmManager": o = getSystemService(Context.ALARM_SERVICE); break;
                case "android.app.job.JobScheduler": o = getSystemService(Context.JOB_SCHEDULER_SERVICE); break;
                case "android.content.ClipboardManager": o = getSystemService(Context.CLIPBOARD_SERVICE); break;
                case "android.view.accessibility.AccessibilityManager": o = getSystemService(Context.ACCESSIBILITY_SERVICE); break;
                case "android.view.inputmethod.InputMethodManager": o = getSystemService(Context.INPUT_METHOD_SERVICE); break;
                case "android.view.textservice.TextServicesManager": o = getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE); break;
                case "android.app.KeyguardManager": o = getSystemService(Context.KEYGUARD_SERVICE); break;
                case "android.os.BatteryManager": o = getSystemService(Context.BATTERY_SERVICE); break;
                case "android.content.pm.PackageManager": o = getPackageManager(); break;
                case "android.content.ContentResolver": o = getContentResolver(); break;
                case "android.app.Activity": o = this; break;
                case "android.view.Window": o = getWindow(); break;
                case "android.view.Display": o = getWindowManager().getDefaultDisplay(); break;
            }
        } catch (Throwable e) { log("target " + cls + " ! " + e); }
        objs.put(cls, o);
        return o;
    }

    static Class<?> cls(String n) throws ClassNotFoundException {
        switch (n) {
            case "int": return int.class; case "long": return long.class; case "boolean": return boolean.class;
            case "float": return float.class; case "double": return double.class; case "short": return short.class;
            case "byte": return byte.class; case "char": return char.class;
        }
        if (n.endsWith("[]")) return java.lang.reflect.Array.newInstance(cls(n.substring(0, n.length() - 2)), 0).getClass();
        try { return Class.forName(n); } catch (ClassNotFoundException e) {
            int k = n.lastIndexOf('.');
            if (k < 0) throw e;
            return cls(n.substring(0, k) + "$" + n.substring(k + 1));
        }
    }

    Object arg(Class<?> t) {
        if (t == int.class) return 0; if (t == long.class) return 0L; if (t == boolean.class) return false;
        if (t == float.class) return 0f; if (t == double.class) return 0d; if (t == short.class) return (short) 0;
        if (t == byte.class) return (byte) 0; if (t == char.class) return 'a';
        if (t == String.class || t == CharSequence.class) return getPackageName();
        if (t.isArray()) return java.lang.reflect.Array.newInstance(t.getComponentType(), 0);
        if (t == ComponentName.class) return new ComponentName(getPackageName(), getPackageName() + ".MainActivity");
        if (t == Intent.class) return new Intent();
        if (t == Uri.class) return Uri.parse("content://settings/system/screen_brightness");
        if (t == Bundle.class) return new Bundle();
        if (t == Handler.class) return new Handler(Looper.getMainLooper());
        if (t == android.os.UserHandle.class) return Process.myUserHandle();
        if (t == java.util.concurrent.Executor.class) return (java.util.concurrent.Executor) Runnable::run;
        if (t == java.util.List.class || t == java.util.Collection.class) return new java.util.ArrayList<>();
        if (t == java.util.Set.class) return new java.util.HashSet<>();
        if (t == java.util.Map.class) return new HashMap<>();
        if (t == Context.class) return this;
        if (t == android.content.IntentFilter.class) return new android.content.IntentFilter("dexvm.TEST");
        if (t.isInterface()) {
            try {
                return java.lang.reflect.Proxy.newProxyInstance(t.getClassLoader(), new Class<?>[]{t}, (p, m, a) -> {
                    Class<?> r = m.getReturnType();
                    if (r == boolean.class) return false;
                    if (r == int.class) return 0; if (r == long.class) return 0L;
                    if (r == float.class) return 0f; if (r == double.class) return 0d;
                    if (m.getName().equals("hashCode")) return 1; if (m.getName().equals("toString")) return "proxy";
                    if (m.getName().equals("equals")) return p == a[0];
                    return null;
                });
            } catch (Throwable e) { return null; }
        }
        if (!Modifier.isAbstract(t.getModifiers())) {
            try { return t.getConstructor().newInstance(); } catch (Throwable e) { /* null */ }
        }
        return null;
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        new Thread(this::sweep, "sweep").start();
    }

    void sweep() {
        String[] lines = SweepList.all().split("\n");
        int ok = 0, err = 0, slow = 0, none = 0;
        for (String line : lines) {
            String[] p = line.split("\\|", -1);
            String name = p[0].substring(p[0].lastIndexOf('.') + 1) + "." + p[1];
            Object o = target(p[0]);
            if (o == null) { none++; continue; }
            Method m;
            final Object[] args;
            try {
                String[] ps = p[2].isEmpty() ? new String[0] : p[2].split(",");
                Class<?>[] ts = new Class<?>[ps.length];
                for (int i = 0; i < ps.length; i++) ts[i] = cls(ps[i]);
                m = cls(p[0]).getMethod(p[1], ts);
                args = new Object[ts.length];
                for (int i = 0; i < ts.length; i++) args[i] = arg(ts[i]);
            } catch (Throwable e) { none++; log("skip " + name + " " + e); continue; }
            log("call " + name + "(" + p[2] + ")");
            final Method mm = m; final Object oo = o;
            final Object[] res = new Object[1];
            Thread t = new Thread(() -> {
                try { Object r = mm.invoke(oo, args); res[0] = "= " + r; }
                catch (java.lang.reflect.InvocationTargetException e) { res[0] = "! " + e.getCause(); }
                catch (Throwable e) { res[0] = "! " + e; }
            });
            t.setDaemon(true);
            t.start();
            try { t.join(1500); } catch (InterruptedException e) { }
            if (t.isAlive()) { slow++; log("  slow " + name); continue; }
            String r = String.valueOf(res[0]);
            if (r.length() > 160) r = r.substring(0, 160);
            if (r.startsWith("!")) err++; else ok++;
            log("  " + r);
        }
        log("DONE ok " + ok + " err " + err + " slow " + slow + " none " + none);
    }
}
