package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（ConnectivityService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class ConnectivityServiceDefaults extends android.net.IConnectivityManager.Stub {
    protected ConnectivityServiceDefaults() { super(); }
    @Override public void allowLocalNetAccess(int p0, int p1, java.util.List<java.lang.String> p2) { throw DefHit.deny("ConnectivityService.allowLocalNetAccess", "android.permission.NETWORK_SETTINGS"); }
    @Override public void declareNetworkRequestUnfulfillable(android.net.NetworkRequest p0) { throw DefHit.deny("ConnectivityService.declareNetworkRequestUnfulfillable", "android.permission.NETWORK_FACTORY"); }
    @Override public void factoryReset() { throw DefHit.deny("ConnectivityService.factoryReset", "android.permission.NETWORK_SETTINGS"); }
    @Override public android.net.NetworkState[] getAllNetworkState() { throw DefHit.deny("ConnectivityService.getAllNetworkState", "android.permission.NETWORK_SETTINGS"); }
    @Override public java.util.List<android.net.NetworkStateSnapshot> getAllNetworkStateSnapshots() { throw DefHit.deny("ConnectivityService.getAllNetworkStateSnapshots", "android.permission.NETWORK_SETTINGS"); }
    @Override public android.os.IBinder getCompanionDeviceManagerProxyService() { throw DefHit.deny("ConnectivityService.getCompanionDeviceManagerProxyService", "android.permission.NETWORK_STACK"); }
    @Override public android.net.NetworkRequest getDefaultRequest() { throw DefHit.deny("ConnectivityService.getDefaultRequest", "android.permission.NETWORK_STACK"); }
    @Override public android.os.IBinder getRoutingCoordinatorService() { throw DefHit.deny("ConnectivityService.getRoutingCoordinatorService", "android.permission.NETWORK_STACK"); }
    @Override public boolean isConnectivityServiceFeatureEnabledForTesting(java.lang.String p0) { throw DefHit.deny("ConnectivityService.isConnectivityServiceFeatureEnabledForTesting", "android.permission.NETWORK_SETTINGS"); }
    @Override public void offerNetwork(int p0, android.net.NetworkScore p1, android.net.NetworkCapabilities p2, android.net.connectivity.android.net.INetworkOfferCallback p3) { throw DefHit.deny("ConnectivityService.offerNetwork", "android.permission.NETWORK_FACTORY"); }
    @Override public void onOttCallStateChanged(int p0, boolean p1) { throw DefHit.deny("ConnectivityService.onOttCallStateChanged", "android.permission.NETWORK_STACK"); }
    @Override public void registerConnectivityDiagnosticsCallback(android.net.IConnectivityDiagnosticsCallback p0, android.net.NetworkRequest p1, java.lang.String p2) { /* 本物と同じ答え */ }
    @Override public android.net.connectivity.android.net.NetworkAndAgentRegistryParcelable registerNetworkAgent(android.net.INetworkAgent p0, android.net.NetworkInfo p1, android.net.LinkProperties p2, android.net.NetworkCapabilities p3, android.net.NetworkScore p4, android.net.connectivity.android.net.LocalNetworkConfig p5, android.net.NetworkAgentConfig p6, int p7) { throw DefHit.deny("ConnectivityService.registerNetworkAgent", "android.permission.NETWORK_FACTORY"); }
    @Override public int registerNetworkProvider(android.os.Messenger p0, java.lang.String p1) { throw DefHit.deny("ConnectivityService.registerNetworkProvider", "android.permission.NETWORK_FACTORY"); }
    @Override public void registerQosSocketCallback(android.net.QosSocketInfo p0, android.net.connectivity.android.net.IQosCallback p1) { DefHit.nofeat("ConnectivityService.registerQosSocketCallback", "通信の質（QoS）の知らせは無い");}
    @Override public void registerQuicConnectionClosePayload(android.os.ParcelFileDescriptor p0, byte[] p1) { /* 本物と同じ答え */ }
    @Override public void releasePendingNetworkRequest(android.app.PendingIntent p0) { /* 本物と同じ答え */ }
    @Override public void replaceFirewallChain(int p0, int[] p1) { throw DefHit.deny("ConnectivityService.replaceFirewallChain", "android.permission.NETWORK_SETTINGS"); }
    @Override public void reportInetCondition(int p0, int p1) { DefHit.need("ConnectivityService.reportInetCondition", "android.permission.INTERNET");}
    @Override public void setAcceptPartialConnectivity(android.net.Network p0, boolean p1, boolean p2) { throw DefHit.deny("ConnectivityService.setAcceptPartialConnectivity", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setAcceptUnvalidated(android.net.Network p0, boolean p1, boolean p2) { throw DefHit.deny("ConnectivityService.setAcceptUnvalidated", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setAirplaneMode(boolean p0) { throw DefHit.deny("ConnectivityService.setAirplaneMode", "android.permission.NETWORK_AIRPLANE_MODE"); }
    @Override public void setAvoidUnvalidated(android.net.Network p0) { throw DefHit.deny("ConnectivityService.setAvoidUnvalidated", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setDataSaverEnabled(boolean p0) { throw DefHit.deny("ConnectivityService.setDataSaverEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setFirewallChainEnabled(int p0, boolean p1) { throw DefHit.deny("ConnectivityService.setFirewallChainEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setGlobalProxy(android.net.ProxyInfo p0) { throw DefHit.deny("ConnectivityService.setGlobalProxy", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setLegacyLockdownVpnEnabled(boolean p0) { throw DefHit.deny("ConnectivityService.setLegacyLockdownVpnEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setOemNetworkPreference(android.net.OemNetworkPreferences p0, android.net.connectivity.android.net.IOnCompleteListener p1) { throw DefHit.deny("ConnectivityService.setOemNetworkPreference", "android.permission.CONTROL_OEM_PAID_NETWORK_PREFERENCE"); }
    @Override public void setProfileNetworkPreferences(android.os.UserHandle p0, java.util.List<android.net.ProfileNetworkPreference> p1, android.net.connectivity.android.net.IOnCompleteListener p2) { throw DefHit.deny("ConnectivityService.setProfileNetworkPreferences", "android.permission.NETWORK_STACK"); }
    @Override public void setProvisioningNotificationVisible(boolean p0, int p1, java.lang.String p2) { throw DefHit.deny("ConnectivityService.setProvisioningNotificationVisible", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setRequireVpnForUids(boolean p0, android.net.UidRange[] p1) { throw DefHit.deny("ConnectivityService.setRequireVpnForUids", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setTestAllowBadWifiUntil(long p0) { throw DefHit.deny("ConnectivityService.setTestAllowBadWifiUntil", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setTestLowTcpPollingTimerForKeepalive(long p0) { throw DefHit.deny("ConnectivityService.setTestLowTcpPollingTimerForKeepalive", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setUidFirewallRule(int p0, int p1, int p2) { throw DefHit.deny("ConnectivityService.setUidFirewallRule", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setVpnNetworkPreference(java.lang.String p0, android.net.UidRange[] p1) { throw DefHit.deny("ConnectivityService.setVpnNetworkPreference", "android.permission.NETWORK_SETTINGS"); }
    @Override public void simulateDataStall(int p0, long p1, android.net.Network p2, android.os.PersistableBundle p3) { throw DefHit.deny("ConnectivityService.simulateDataStall", "android.permission.MANAGE_TEST_NETWORKS"); }
    @Override public void startCaptivePortalApp(android.net.Network p0) { throw DefHit.deny("ConnectivityService.startCaptivePortalApp", "android.permission.NETWORK_SETTINGS"); }
    @Override public void startCaptivePortalAppInternal(android.net.Network p0, android.os.Bundle p1) { throw DefHit.deny("ConnectivityService.startCaptivePortalAppInternal", "android.permission.NETWORK_STACK"); }
    @Override public void startNattKeepalive(android.net.Network p0, int p1, android.net.connectivity.android.net.ISocketKeepaliveCallback p2, java.lang.String p3, int p4, java.lang.String p5) { throw DefHit.deny("ConnectivityService.startNattKeepalive", "android.permission.PACKET_KEEPALIVE_OFFLOAD"); }
    @Override public android.os.IBinder startOrGetTestNetworkService() { throw DefHit.deny("ConnectivityService.startOrGetTestNetworkService", "android.permission.MANAGE_TEST_NETWORKS"); }
    @Override public void startTcpKeepalive(android.net.Network p0, android.os.ParcelFileDescriptor p1, int p2, android.net.connectivity.android.net.ISocketKeepaliveCallback p3) { throw DefHit.deny("ConnectivityService.startTcpKeepalive", "android.permission.PACKET_KEEPALIVE_OFFLOAD"); }
    @Override public void stopKeepalive(android.net.connectivity.android.net.ISocketKeepaliveCallback p0) { /* 本物と同じ答え */ }
    @Override public void systemReady() { throw DefHit.deny("ConnectivityService.systemReady", "android.permission.NETWORK_STACK"); }
    @Override public void unofferNetwork(android.net.connectivity.android.net.INetworkOfferCallback p0) { throw DefHit.deny("ConnectivityService.unofferNetwork", "android.permission.NETWORK_FACTORY"); }
    @Override public void unregisterConnectivityDiagnosticsCallback(android.net.IConnectivityDiagnosticsCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterNetworkProvider(android.os.Messenger p0) { throw DefHit.deny("ConnectivityService.unregisterNetworkProvider", "android.permission.NETWORK_FACTORY"); }
    @Override public void unregisterQosCallback(android.net.connectivity.android.net.IQosCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterQuicConnectionClosePayload(android.os.ParcelFileDescriptor p0) { /* 本物と同じ答え */ }
}
