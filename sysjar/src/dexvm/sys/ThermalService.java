package dexvm.sys;

import android.os.IThermalService;

/** 本物の ThermalManagerService（"thermalservice"、PowerManager が使う）の代わり。いつも熱くない */
public abstract class ThermalService extends ThermalServiceDefaults {
    @Override public int getCurrentThermalStatus() { return 0; }

    // --- step53: 熱の具合。iPad の温度は分からないので「冷えている」と答え、聞く人には今の具合を 1 回知らせる ---
    @Override public float getThermalHeadroom(int forecastSeconds) { return 0.3f; }   // 1.0 で熱くて遅くなる手前
    @Override public float[] getThermalHeadroomThresholds() { return new float[] { Float.NaN, 0.7f, 0.85f, 1f, 1.1f, 1.2f, 1.3f }; }
    @Override public boolean registerThermalStatusListener(android.os.IThermalStatusListener l) {
        if (l == null) return false;
        try { l.onStatusChange(0); } catch (Exception e) { }
        return true;
    }
    @Override public boolean unregisterThermalStatusListener(android.os.IThermalStatusListener l) { return l != null; }
    // Android 17 の「機器ごと」の形（PowerManager.addThermalStatusListener はこちらを使い、false だと例外になる）
    @Override public int getCurrentThermalStatusForDevice(int deviceId) { return 0; }
    @Override public boolean registerThermalStatusListenerForDevice(int deviceId, android.os.IThermalStatusListener l) { return registerThermalStatusListener(l); }
    @Override public boolean registerThermalEventListener(android.os.IThermalEventListener l) { return l != null; }
    @Override public boolean registerThermalEventListenerWithType(android.os.IThermalEventListener l, int type) { return l != null; }
    @Override public boolean unregisterThermalEventListener(android.os.IThermalEventListener l) { return l != null; }
}
