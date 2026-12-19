package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（LocationManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class LocationManagerServiceDefaults extends android.location.ILocationManager.Stub {
    protected LocationManagerServiceDefaults() { super(); }
    protected LocationManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public void addGnssMeasurementsListener(android.location.GnssMeasurementRequest p0, android.location.IGnssMeasurementsListener p1, java.lang.String p2, java.lang.String p3, java.lang.String p4) { DefHit.need("LocationManagerService.addGnssMeasurementsListener", "android.permission.ACCESS_FINE_LOCATION");}
    @Override public void addGnssNavigationMessageListener(android.location.IGnssNavigationMessageListener p0, java.lang.String p1, java.lang.String p2, java.lang.String p3) { DefHit.need("LocationManagerService.addGnssNavigationMessageListener", "android.permission.ACCESS_FINE_LOCATION");}
    @Override public void addProviderRequestListener(android.location.provider.IProviderRequestListener p0) { throw DefHit.deny("LocationManagerService.addProviderRequestListener", "android.permission.LOCATION_HARDWARE"); }
    @Override public void addTestProvider(java.lang.String p0, android.location.provider.ProviderProperties p1, java.util.List<java.lang.String> p2, java.lang.String p3, java.lang.String p4) { /* 本物と同じ答え */ }
    @Override public void flushGnssBatch() { throw DefHit.deny("LocationManagerService.flushGnssBatch", "android.permission.LOCATION_HARDWARE"); }
    @Override public void injectGnssMeasurementCorrections(android.location.GnssMeasurementCorrections p0) { throw DefHit.deny("LocationManagerService.injectGnssMeasurementCorrections", "android.permission.LOCATION_HARDWARE"); }
    @Override public void injectLocation(android.location.Location p0) { throw DefHit.deny("LocationManagerService.injectLocation", "android.permission.LOCATION_HARDWARE"); }
    @Override public void registerGnssStatusCallback(android.location.IGnssStatusListener p0, java.lang.String p1, java.lang.String p2, java.lang.String p3) { DefHit.need("LocationManagerService.registerGnssStatusCallback", "android.permission.ACCESS_FINE_LOCATION");}
    @Override public void registerLocationPendingIntent(java.lang.String p0, android.location.LocationRequest p1, android.app.PendingIntent p2, java.lang.String p3, java.lang.String p4) { DefHit.need("LocationManagerService.registerLocationPendingIntent", "android.permission.ACCESS_COARSE_LOCATION");}
    @Override public void removeGeofence(android.app.PendingIntent p0) { /* 本物と同じ答え */ }
    @Override public void removeGnssMeasurementsListener(android.location.IGnssMeasurementsListener p0) { /* 本物と同じ答え */ }
    @Override public void removeGnssNavigationMessageListener(android.location.IGnssNavigationMessageListener p0) { /* 本物と同じ答え */ }
    @Override public void removeProviderRequestListener(android.location.provider.IProviderRequestListener p0) { /* 本物と同じ答え */ }
    @Override public void requestGeofence(android.location.Geofence p0, android.app.PendingIntent p1, java.lang.String p2, java.lang.String p3) { DefHit.need("LocationManagerService.requestGeofence", "android.permission.ACCESS_FINE_LOCATION");}
    @Override public void setAdasGnssLocationEnabledForUser(boolean p0, int p1) { throw DefHit.deny("LocationManagerService.setAdasGnssLocationEnabledForUser", "android.permission.LOCATION_BYPASS"); }
    @Override public void setAutomotiveGnssSuspended(boolean p0) { throw DefHit.deny("LocationManagerService.setAutomotiveGnssSuspended", "android.permission.CONTROL_AUTOMOTIVE_GNSS"); }
    @Override public void setExtraLocationControllerPackage(java.lang.String p0) { throw DefHit.deny("LocationManagerService.setExtraLocationControllerPackage", "android.permission.LOCATION_HARDWARE"); }
    @Override public void setExtraLocationControllerPackageEnabled(boolean p0) { throw DefHit.deny("LocationManagerService.setExtraLocationControllerPackageEnabled", "android.permission.LOCATION_HARDWARE"); }
    @Override public void setLocationEnabledForUser(boolean p0, int p1) { throw DefHit.deny("LocationManagerService.setLocationEnabledForUser", "android.permission.WRITE_SECURE_SETTINGS"); }
    @Override public void setTestProviderLocation(java.lang.String p0, android.location.Location p1, java.lang.String p2, java.lang.String p3) { /* 本物と同じ答え */ }
    @Override public void startGnssBatch(long p0, android.location.ILocationListener p1, java.lang.String p2, java.lang.String p3, java.lang.String p4) { throw DefHit.deny("LocationManagerService.startGnssBatch", "android.permission.LOCATION_HARDWARE"); }
    @Override public void stopGnssBatch() { throw DefHit.deny("LocationManagerService.stopGnssBatch", "android.permission.LOCATION_HARDWARE"); }
    @Override public void unregisterGnssStatusCallback(android.location.IGnssStatusListener p0) { /* 本物と同じ答え */ }
    @Override public void unregisterLocationPendingIntent(android.app.PendingIntent p0) { /* 本物と同じ答え */ }
}
