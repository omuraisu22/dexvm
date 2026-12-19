package dexvm.sys;

import android.content.pm.FeatureInfo;
import java.util.ArrayList;

/** この「端末」が持つ機能（PackageManager.hasSystemFeature の答え）。iPad の中の Android らしく、電話・カメラ・GPS などは無し */
public final class Features {
    private Features() {}
    static final String[] NAMES = {
        "android.hardware.touchscreen", "android.hardware.touchscreen.multitouch", "android.hardware.touchscreen.multitouch.distinct",
        "android.hardware.touchscreen.multitouch.jazzhand", "android.hardware.faketouch", "android.hardware.screen.portrait",
        "android.hardware.screen.landscape", "android.hardware.wifi", "android.hardware.audio.output", "android.hardware.ram.normal",
        "android.software.app_widgets", "android.software.home_screen", "android.software.input_methods", "android.software.backup",
        "android.software.print", "android.software.webview", "android.software.activities_on_secondary_displays",
        "android.software.picture_in_picture", "android.software.autofill", "android.software.cant_save_state",
        "android.software.companion_device_setup", "android.software.credentials", "android.software.midi",
    };
    /** OpenGL ES の版（3.0）。本物は reqGlEsVersion を名前なしの FeatureInfo で持つ */
    static final int GLES_VERSION = 0x00030000;

    public static boolean has(String name) {
        for (String n : NAMES) if (n.equals(name)) return true;
        return false;
    }

    public static ArrayList<FeatureInfo> list() {
        ArrayList<FeatureInfo> out = new ArrayList<>();
        for (String n : NAMES) {
            FeatureInfo f = new FeatureInfo();
            f.name = n;
            out.add(f);
        }
        FeatureInfo gl = new FeatureInfo();
        gl.reqGlEsVersion = GLES_VERSION;
        out.add(gl);
        return out;
    }
}
