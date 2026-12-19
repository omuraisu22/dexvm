package com.example.rttest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.lang.reflect.Field;

/** Runtime のメモリ・CPU の数と、リフレクションで Unsafe を取る（HiddenApiBypass のやり方）を確かめる */
public class MainActivity extends Activity {
    static void t(String name, Runnable r) {
        try { r.run(); } catch (Throwable e) { Log.i("R", "RT " + name + " FAIL " + e); }
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        final Runtime rt = Runtime.getRuntime();
        t("max", () -> Log.i("R", "RT maxMemory " + (rt.maxMemory() >> 20) + "MB"));
        t("total", () -> Log.i("R", "RT totalMemory>0 " + (rt.totalMemory() > 0)));
        t("free", () -> Log.i("R", "RT free<=total " + (rt.freeMemory() <= rt.totalMemory() && rt.freeMemory() >= 0)));
        t("cpu", () -> Log.i("R", "RT cpus>0 " + (rt.availableProcessors() > 0)));
        t("gc", () -> { rt.gc(); System.gc(); rt.runFinalization(); Log.i("R", "RT gc ok"); });
        t("used", () -> Log.i("R", "RT used<max " + (rt.totalMemory() - rt.freeMemory() < rt.maxMemory())));
        t("am", () -> {
            android.app.ActivityManager am = (android.app.ActivityManager) getSystemService(ACTIVITY_SERVICE);
            Log.i("R", "RT memoryClass " + am.getMemoryClass() + " large " + am.getLargeMemoryClass());
        });
        t("prim", () -> Log.i("R", "RT prim " + Boolean.TYPE.getName() + " " + boolean.class.getName() + " " + Boolean.TYPE.isPrimitive()
            + " " + (Boolean.TYPE == boolean.class) + " " + int.class + " " + Integer.TYPE.getSimpleName() + " " + void.class.getName()
            + " " + int[].class.getName() + " " + Boolean.class.getName() + " " + double.class.getName() + " " + char.class.getName()));
        t("primarr", () -> { try { Log.i("R", "RT primarr " + Class.forName("[I").getComponentType().getName() + " " + int[].class.getSimpleName()); } catch (Exception e) { Log.i("R", "RT primarr FAIL " + e); } });
        t("bypass", Bypass::run);
        t("hab", Bypass::hab);
        t("unsafe", () -> {
            try {
                Class<?> u = Class.forName("sun.misc.Unsafe");
                Object o = u.getDeclaredMethod("getUnsafe").invoke(null);
                Log.i("R", "RT unsafe " + (o != null));
            } catch (Exception e) { Log.i("R", "RT unsafe FAIL " + e); }
        });
    }
}
