package com.example.svctest;

import android.app.Activity;
import android.app.ActivityManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.media.AudioManager;
import android.net.ConnectivityManager;
import android.os.Bundle;
import android.util.Log;

public class MainActivity extends Activity {
    static void log(String s) { Log.i("SV", s); }
    interface T { Object run() throws Throwable; }
    static void t(String name, T t) {
        try { log(name + " = " + t.run()); } catch (Throwable e) { log(name + " ! " + e); }
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        AudioManager am = (AudioManager) getSystemService(Context.AUDIO_SERVICE);
        ActivityManager act = (ActivityManager) getSystemService(Context.ACTIVITY_SERVICE);
        ConnectivityManager cm = (ConnectivityManager) getSystemService(Context.CONNECTIVITY_SERVICE);
        PackageManager pm = getPackageManager();
        t("minVolume voice", () -> am.getStreamMinVolume(AudioManager.STREAM_VOICE_CALL));
        t("minVolume music", () -> am.getStreamMinVolume(AudioManager.STREAM_MUSIC));
        t("playbackConfigs", () -> am.getActivePlaybackConfigurations().size());
        t("runningTasks", () -> act.getRunningTasks(5).size());
        t("recentTasks", () -> act.getRecentTasks(5, 0).size());
        t("errorState", () -> String.valueOf(act.getProcessesInErrorState()));
        t("defaultNetActive", () -> cm.isDefaultNetworkActive());
        t("sigCheck", () -> {
            PackageInfo pi = pm.getPackageInfo(getPackageName(), PackageManager.GET_SIGNING_CERTIFICATES);
            byte[] cert = pi.signingInfo.getApkContentsSigners()[0].toByteArray();
            byte[] sha = java.security.MessageDigest.getInstance("SHA-256").digest(cert);
            return pm.hasSigningCertificate(getPackageName(), cert, PackageManager.CERT_INPUT_RAW_X509)
                + "/" + pm.hasSigningCertificate(getPackageName(), sha, PackageManager.CERT_INPUT_SHA256)
                + "/" + pm.hasSigningCertificate(getPackageName(), new byte[32], PackageManager.CERT_INPUT_SHA256);
        });
        log("done");
        finish();
    }
}
