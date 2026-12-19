package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ThermalService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ThermalServiceDefaults extends android.os.IThermalService.Stub {
    protected ThermalServiceDefaults() { super(); }
    @Override public android.os.CoolingDevice[] getCurrentCoolingDevices() { throw DefHit.deny("ThermalService.getCurrentCoolingDevices", "android.permission.DEVICE_POWER"); }
    @Override public android.os.CoolingDevice[] getCurrentCoolingDevicesWithType(int p0) { throw DefHit.deny("ThermalService.getCurrentCoolingDevicesWithType", "android.permission.DEVICE_POWER"); }
    @Override public android.os.Temperature[] getCurrentTemperatures() { throw DefHit.deny("ThermalService.getCurrentTemperatures", "android.permission.DEVICE_POWER"); }
    @Override public android.os.Temperature[] getCurrentTemperaturesWithType(int p0) { throw DefHit.deny("ThermalService.getCurrentTemperaturesWithType", "android.permission.DEVICE_POWER"); }
    @Override public boolean registerThermalHeadroomListener(android.os.IThermalHeadroomListener p0) { /* 本物と同じ答え */ return false; }
    @Override public boolean unregisterThermalHeadroomListener(android.os.IThermalHeadroomListener p0) { /* 本物と同じ答え */ return false; }
}
