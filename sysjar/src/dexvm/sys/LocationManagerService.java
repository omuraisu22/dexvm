package dexvm.sys;

import android.location.ILocationManager;
import java.util.ArrayList;
import java.util.List;

/** 本物の LocationManagerService（"location"）の代わり。位置の仕組みはあるが、まだ位置は届かない */
public abstract class LocationManagerService extends LocationManagerServiceDefaults {
    private static List<String> providers() {
        ArrayList<String> l = new ArrayList<>();
        l.add("passive"); l.add("network"); l.add("gps"); l.add("fused");
        return l;
    }
    @Override public List<String> getAllProviders() { return providers(); }
    @Override public List<String> getProviders(android.location.Criteria c, boolean enabledOnly) { return providers(); }
    @Override public String getBestProvider(android.location.Criteria c, boolean enabledOnly) { return "network"; }
    @Override public boolean hasProvider(String p) { return providers().contains(p); }
    @Override public boolean isLocationEnabledForUser(int userId) { return true; }
    @Override public boolean isProviderEnabledForUser(String p, int userId) { return providers().contains(p); }
    @Override public android.location.Location getLastLocation(String p, android.location.LastLocationRequest r, String pkg, String tag) { return null; }
    @Override public void registerLocationListener(String p, android.location.LocationRequest r, android.location.ILocationListener l, String pkg, String tag, String id) {}
    @Override public void unregisterLocationListener(android.location.ILocationListener l) {}

    @Override public android.location.provider.ProviderProperties getProviderProperties(String p) {
        if (!providers().contains(p)) return null;
        return new android.location.provider.ProviderProperties.Builder().setAccuracy(2).setPowerUsage(1).build();
    }
    @Override public android.location.GnssCapabilities getGnssCapabilities() { return new android.location.GnssCapabilities.Builder().build(); }
    @Override public int getGnssYearOfHardware() { return 0; }
    @Override public String getGnssHardwareModelName() { return null; }
    @Override public int getGnssBatchSize() { return 0; }
    @Override public java.util.List getGnssAntennaInfos() { return null; }
    @Override public android.location.LocationTime getGnssTimeMillis() { return null; }
    @Override public boolean isGeocodeAvailable() { return false; }
    @Override public String[] getBackgroundThrottlingWhitelist() { return new String[0]; }
    @Override public android.os.PackageTagsList getIgnoreSettingsAllowlist() { return new android.os.PackageTagsList.Builder().build(); }
    @Override public android.os.PackageTagsList getAdasAllowlist() { return new android.os.PackageTagsList.Builder().build(); }
    @Override public List<String> getProviderPackages(String p) { return new ArrayList<>(); }
    @Override public boolean isProviderPackage(String p, String pkg, String tag) { return false; }
    @Override public String getExtraLocationControllerPackage() { return null; }
    @Override public boolean isExtraLocationControllerPackageEnabled() { return false; }
    @Override public boolean isAdasGnssLocationEnabledForUser(int u) { return false; }
    @Override public boolean isAutomotiveGnssSuspended() { return false; }
    /** 今の位置を 1 回だけ欲しい（位置はまだ無いので、すぐ「無し」で答える） */
    @Override public android.os.ICancellationSignal getCurrentLocation(String p, android.location.LocationRequest r, android.location.ILocationCallback cb, String pkg, String tag, String id) {
        try { if (cb != null) cb.onLocation(null); } catch (Exception e) {}
        return null;
    }

    // --- step53: GPS の部品は無いので、NMEA 文やアンテナの知らせは来ない
    @Override public void registerGnssNmeaCallback(android.location.IGnssNmeaListener l, String pkg, String tag, String id) {}
    @Override public void unregisterGnssNmeaCallback(android.location.IGnssNmeaListener l) {}
    @Override public void addGnssAntennaInfoListener(android.location.IGnssAntennaInfoListener l, String pkg, String tag, String id) {}
    @Override public void removeGnssAntennaInfoListener(android.location.IGnssAntennaInfoListener l) {}
    // 位置の係への特別な命令は、受け取るだけ
    @Override public void sendExtraCommand(String provider, String command, android.os.Bundle extras) {}
    // 試験用の位置の係は作れないので、消す・切り替える頼みは何もしない
    @Override public void removeTestProvider(String provider, String pkg, String tag) {}
    @Override public void setTestProviderEnabled(String provider, boolean enabled, String pkg, String tag) {}
    // --- step56k
    // 住所の検索: 本物は検索の部品（geocoder）が無い時、知らせで「失敗」を返す
    @Override public void forwardGeocode(android.location.provider.ForwardGeocodeRequest req, android.location.provider.IGeocodeCallback cb) {
        if (cb != null) try { cb.onError("Service not Available"); } catch (Exception e) { }
    }
    @Override public void reverseGeocode(android.location.provider.ReverseGeocodeRequest req, android.location.provider.IGeocodeCallback cb) {
        if (cb != null) try { cb.onError("Service not Available"); } catch (Exception e) { }
    }
    // ためている位置を出し切る: ためていないので、すぐ「終わった」
    @Override public void requestListenerFlush(String provider, android.location.ILocationListener l, int requestCode) {
        if (l != null) try { l.onFlushComplete(requestCode); } catch (Exception e) { }
    }
    @Override public void requestPendingIntentFlush(String provider, android.app.PendingIntent pi, int requestCode) {
        if (pi == null) return;
        android.content.Intent i = new android.content.Intent();
        i.putExtra(android.location.LocationManager.KEY_FLUSH_COMPLETE, requestCode);
        try { pi.send(android.app.ActivityThread.currentApplication(), 0, i); } catch (Exception e) { }
    }
}
