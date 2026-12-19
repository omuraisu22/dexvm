package dexvm.sys;

import android.os.BatteryManager;
import android.os.BatteryProperty;
import android.os.IBatteryPropertiesRegistrar;

/** 本物の電池の係（"batteryproperties"、本物は healthd）の代わり。いつも満タンで電源につながっている */
public abstract class BatteryService extends IBatteryPropertiesRegistrar.Stub {
    @Override public int getProperty(int id, BatteryProperty prop) {
        if (id == BatteryManager.BATTERY_PROPERTY_CAPACITY) { prop.setLong(100); return 0; }
        if (id == BatteryManager.BATTERY_PROPERTY_STATUS) { prop.setLong(BatteryManager.BATTERY_STATUS_FULL); return 0; }
        prop.setLong(Long.MIN_VALUE); return -22;   // 知らない（本物は -EINVAL 相当で Long.MIN_VALUE）
    }
    @Override public void scheduleUpdate() {}
}
