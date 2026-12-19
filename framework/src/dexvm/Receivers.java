package dexvm;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.Handler;
import android.os.Looper;
import java.util.ArrayList;

/** アプリの中だけの放送。電池などの「残る放送」は決まった中身を返す */
public final class Receivers {
    private static final ArrayList<Object[]> list = new ArrayList<>();
    private Receivers() {}
    public static Intent register(Object ctx, BroadcastReceiver r, IntentFilter f) {
        if (r != null && f != null) list.add(new Object[] { r, f, ctx });
        if (f != null && f.hasAction("android.intent.action.BATTERY_CHANGED")) {
            Intent i = new Intent("android.intent.action.BATTERY_CHANGED");
            i.putExtra("level", 100); i.putExtra("scale", 100); i.putExtra("status", 5); i.putExtra("plugged", 0);
            i.putExtra("present", true); i.putExtra("health", 2);
            return i;
        }
        return null;
    }
    public static void unregister(BroadcastReceiver r) {
        for (int i = list.size() - 1; i >= 0; i--) if (list.get(i)[0] == r) list.remove(i);
    }
    public static void send(Object ctx, final Intent in) {
        final String act = in.getAction();
        for (final Object[] e : new ArrayList<>(list)) {
            if (act != null && ((IntentFilter) e[1]).hasAction(act)) {
                new Handler(Looper.getMainLooper()).post(new Runnable() { public void run() {
                    ((BroadcastReceiver) e[0]).onReceive((Context) e[2], in);
                } });
            }
        }
    }
}
