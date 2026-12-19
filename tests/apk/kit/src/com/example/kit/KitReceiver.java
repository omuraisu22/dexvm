package com.example.kit;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/** マニフェストの受け手 */
public class KitReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) { Log.i("KIT", "ASYNC OK   manifest receiver " + i.getAction()); }
}
