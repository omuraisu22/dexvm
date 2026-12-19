package com.example.svc3b;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.util.Log;

public class MainActivity extends Activity {
    Handler h = new Handler();
    static void p(String s) { Log.i("PT", s); }
    interface R0 { void run() throws Throwable; }
    static void t(String n, R0 r) { try { r.run(); } catch (Throwable e) { p(n + " -> " + e.getClass().getSimpleName() + ": " + e.getMessage()); } }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        p("main created");
        startActivityForResult(new Intent(this, Sub.class), 7);
        h.postDelayed(() -> { p("finishActivity(7)"); finishActivity(7); }, 800);
        h.postDelayed(this::step2, 2000);
    }
    @Override protected void onActivityResult(int rc, int res, Intent data) {
        p("result rc=" + rc + " res=" + res + " data=" + (data == null ? null : data.getStringExtra("r")));
    }
    void step2() {
        t("intentSender", () -> {
            Intent i = new Intent(this, Sub2.class).putExtra("x", "orig");
            android.app.PendingIntent pi = android.app.PendingIntent.getActivity(this, 3, i, android.app.PendingIntent.FLAG_MUTABLE);
            startIntentSenderForResult(pi.getIntentSender(), 8, new Intent().putExtra("f", "fill"), 0, 0, 0);
        });
        h.postDelayed(this::step3, 1500);
    }
    void step3() {
        t("health", () -> {
            android.os.health.SystemHealthManager m = getSystemService(android.os.health.SystemHealthManager.class);
            android.os.health.HealthStats s = m.takeMyUidSnapshot();
            p("health ok key=" + s.getDataType() + " timers=" + s.getTimerKeyCount() + " meas=" + s.getMeasurementKeyCount());
        });
        t("health other", () -> {
            android.os.health.SystemHealthManager m = getSystemService(android.os.health.SystemHealthManager.class);
            m.takeUidSnapshot(1000); p("health other ok (wrong)");
        });
        t("obb", () -> {
            android.os.storage.StorageManager sm = getSystemService(android.os.storage.StorageManager.class);
            boolean r = sm.mountObb(getFilesDir() + "/x.obb", null, new android.os.storage.OnObbStateChangeListener() {
                @Override public void onObbStateChange(String path, int state) { p("obb state=" + state); }
            });
            p("obb mountObb returned " + r);
        });
        t("account", () -> {
            android.accounts.AccountManager.get(this).setPassword(new android.accounts.Account("a", "com.example.t"), "pw");
            p("account setPassword ok (wrong)");
        });
        t("sync", () -> {
            android.accounts.Account a = new android.accounts.Account("a", "com.example.t");
            android.content.ContentResolver.setSyncAutomatically(a, "com.example.auth", true);
            android.content.ContentResolver.setIsSyncable(a, "com.example.auth", 1);
            android.content.ContentResolver.addPeriodicSync(a, "com.example.auth", new Bundle(), 7200);
            p("sync auto=" + android.content.ContentResolver.getSyncAutomatically(a, "com.example.auth")
                + " syncable=" + android.content.ContentResolver.getIsSyncable(a, "com.example.auth")
                + " periodic=" + android.content.ContentResolver.getPeriodicSyncs(a, "com.example.auth").size());
        });
        t("thermal", () -> {
            android.os.PowerManager pm = getSystemService(android.os.PowerManager.class);
            pm.addThermalStatusListener(st -> p("thermal listener " + st));
            p("thermal status=" + pm.getCurrentThermalStatus());
        });
        t("getType", () -> {
            long t0 = System.currentTimeMillis();
            String ty = getContentResolver().getType(android.net.Uri.parse("content://no.such.auth/x"));
            p("getType=" + ty + " slow=" + (System.currentTimeMillis() - t0 > 3000));
        });
        t("media", () -> {
            android.media.session.MediaSession s = new android.media.session.MediaSession(this, "t");
            s.setCallback(new android.media.session.MediaSession.Callback() {
                @Override public void onPlay() { p("media onPlay"); }
                @Override public void onSeekTo(long pos) { p("media onSeekTo " + pos); }
                @Override public boolean onMediaButtonEvent(Intent i) { p("media button"); return super.onMediaButtonEvent(i); }
            });
            s.setActive(true);
            android.media.session.MediaController c = s.getController();
            c.getTransportControls().play();
            c.getTransportControls().seekTo(1234);
            c.dispatchMediaButtonEvent(new android.view.KeyEvent(android.view.KeyEvent.ACTION_DOWN, android.view.KeyEvent.KEYCODE_MEDIA_PAUSE));
        });
        t("windowId", () -> {
            android.view.WindowId w = getWindow().getDecorView().getWindowId();
            p("windowId " + (w != null) + " focused=" + (w == null ? null : w.isFocused()));
        });
        t("battery", () -> {
            android.hardware.input.InputManager im = getSystemService(android.hardware.input.InputManager.class);
            int[] ids = im.getInputDeviceIds();
            if (ids.length == 0) { p("battery no devices"); return; }
            android.view.InputDevice d = im.getInputDevice(ids[0]);
            android.hardware.BatteryState bs = d.getBatteryState();
            p("battery present=" + bs.isPresent() + " status=" + bs.getStatus());
        });
        t("appTask", () -> {
            android.app.ActivityManager am = getSystemService(android.app.ActivityManager.class);
            android.util.Size sz = am.getAppTaskThumbnailSize();
            p("addAppTask=" + am.addAppTask(this, new Intent(this, Sub.class), null,
                android.graphics.Bitmap.createBitmap(Math.max(1, sz.getWidth()), Math.max(1, sz.getHeight()), android.graphics.Bitmap.Config.ARGB_8888)));
        });
        t("uninstall", () -> {
            android.content.Intent r = new android.content.Intent("com.example.svc3b.UNINST").setPackage(getPackageName());
            registerReceiver(new android.content.BroadcastReceiver() {
                @Override public void onReceive(android.content.Context c, Intent i) {
                    p("uninstall status=" + i.getIntExtra(android.content.pm.PackageInstaller.EXTRA_STATUS, -99) + " msg=" + i.getStringExtra(android.content.pm.PackageInstaller.EXTRA_STATUS_MESSAGE));
                }
            }, new android.content.IntentFilter("com.example.svc3b.UNINST"), RECEIVER_NOT_EXPORTED);
            android.app.PendingIntent pi = android.app.PendingIntent.getBroadcast(this, 1, r, android.app.PendingIntent.FLAG_MUTABLE);
            getPackageManager().getPackageInstaller().uninstall("com.other.app", pi.getIntentSender());
        });
        t("constraints", () -> {
            getPackageManager().getPackageInstaller().checkInstallConstraints(java.util.Arrays.asList("com.other.app"),
                new android.content.pm.PackageInstaller.InstallConstraints.Builder().setAppNotForegroundRequired().build(),
                getMainExecutor(), res -> p("constraints satisfied=" + res.areAllConstraintsSatisfied()));
        });
        h.postDelayed(() -> { p("back at root"); onBackPressed(); }, 1000);
        h.postDelayed(() -> p("alive after back finishing=" + isFinishing()), 2500);
    }
}
