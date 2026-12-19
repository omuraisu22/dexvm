package dexvm.sys;

import android.net.wifi.IWifiManager;
import android.net.wifi.WifiManager;

/** 本物の Wi-Fi の係（"wifi"）の代わり。Wi-Fi は入っているが、どこにもつながっていない（通信は ConnectivityService が受け持つ） */
public abstract class WifiService extends WifiServiceDefaults {
    @Override public int getWifiEnabledState() { return WifiManager.WIFI_STATE_ENABLED; }
    @Override public android.net.wifi.WifiInfo getConnectionInfo(String pkg, String tag) { return new android.net.wifi.WifiInfo.Builder().build(); }
    @Override public int getVerboseLoggingLevel() { return 0; }
    @Override public boolean acquireWifiLock(android.os.IBinder b, int mode, String tag, android.os.WorkSource ws, String pkg, android.os.Bundle extras) { return true; }
    @Override public boolean releaseWifiLock(android.os.IBinder b) { return true; }
    // step51: よく使うもの
    @Override public android.net.DhcpInfo getDhcpInfo(String pkg) { return new android.net.DhcpInfo(); }
    @Override public android.net.Network getCurrentNetwork() { return null; }
    @Override public boolean startScan(String pkg, String tag) { return false; }

    // --- step53: アプリが聞くことに、本物の電話（Android 10 より後の決まり）と同じ形で答える ---
    // 電波の強さを 0〜4 の 5 段に（本物の WifiManager と同じ計算: -100dBm 以下 0、-55dBm 以上 4）
    @Override public int calculateSignalLevel(int rssi) {
        if (rssi == Integer.MAX_VALUE || rssi >= -55) return 4;
        if (rssi <= -100) return 0;
        return (rssi + 100) * 4 / 45;
    }
    // 使える周波数と規格（ふつうの電話と同じく 2.4GHz・5GHz、11n・11ac）
    @Override public boolean is24GHzBandSupported() { return true; }
    @Override public boolean is5GHzBandSupported() { return true; }
    @Override public boolean is6GHzBandSupported() { return false; }
    @Override public boolean is60GHzBandSupported() { return false; }
    @Override public boolean isWifiStandardSupported(int std) { return std == 1 || std == 4 || std == 5; }   // LEGACY・11N・11AC
    @Override public boolean isScanThrottleEnabled() { return true; }
    @Override public boolean isScanAlwaysAvailable() { return false; }
    @Override public int getMaxNumberOfChannelsPerRequest() { return 5; }
    // おすすめのネットワーク（アプリが出す候補）: 覚えて、読み返せるようにする（実際につなぎはしない）
    private final java.util.ArrayList<android.net.wifi.WifiNetworkSuggestion> suggestions = new java.util.ArrayList<>();
    @Override public synchronized int addNetworkSuggestions(java.util.List<android.net.wifi.WifiNetworkSuggestion> l, String pkg, String tag) {
        if (l == null || l.isEmpty()) return WifiManager.STATUS_NETWORK_SUGGESTIONS_ERROR_ADD_INVALID;
        for (android.net.wifi.WifiNetworkSuggestion n : l) { suggestions.remove(n); suggestions.add(n); }
        if (suggestions.size() > 1024) return WifiManager.STATUS_NETWORK_SUGGESTIONS_ERROR_ADD_EXCEEDS_MAX_PER_APP;
        return WifiManager.STATUS_NETWORK_SUGGESTIONS_SUCCESS;
    }
    @Override public synchronized int removeNetworkSuggestions(java.util.List<android.net.wifi.WifiNetworkSuggestion> l, String pkg, int action) {
        if (l == null || l.isEmpty()) suggestions.clear(); else suggestions.removeAll(l);
        return WifiManager.STATUS_NETWORK_SUGGESTIONS_SUCCESS;
    }
    @Override public synchronized com.android.wifi.x.com.android.modules.utils.ParceledListSlice<android.net.wifi.WifiNetworkSuggestion> getNetworkSuggestions(String pkg) {
        return new com.android.wifi.x.com.android.modules.utils.ParceledListSlice<>(new java.util.ArrayList<>(suggestions));
    }
    // Android 10 より後のふつうのアプリは、Wi-Fi の設定を直接いじれない（本物と同じく -1・false を返す）
    @Override public int addOrUpdateNetwork(android.net.wifi.WifiConfiguration c, String pkg, android.os.Bundle extras) { return -1; }
    @Override public boolean removeNetwork(int netId, String pkg) { return false; }
    @Override public boolean enableNetwork(int netId, boolean disableOthers, String pkg) { return false; }
    @Override public boolean disableNetwork(int netId, String pkg) { return false; }
    @Override public boolean reconnect(String pkg) { return false; }
    @Override public boolean reassociate(String pkg) { return false; }
    @Override public boolean disconnect(String pkg) { return false; }
    @Override public boolean setWifiEnabled(String pkg, boolean enable) { return false; }
    // 待たせる形の問い: すぐ答える（無い・できない）
    @Override public void isTdlsOperationCurrentlyAvailable(android.net.wifi.IBooleanListener l) { try { if (l != null) l.onResult(false); } catch (Exception e) { } }
    @Override public void getMaxSupportedConcurrentTdlsSessions(android.net.wifi.IIntegerListener l) { try { if (l != null) l.onResult(0); } catch (Exception e) { } }
    @Override public void getNumberOfEnabledTdlsSessions(android.net.wifi.IIntegerListener l) { try { if (l != null) l.onResult(0); } catch (Exception e) { } }
    @Override public void enableTdlsWithRemoteIpAddress(String ip, boolean enable, android.net.wifi.IBooleanListener l) { try { if (l != null) l.onResult(false); } catch (Exception e) { } }
    @Override public void enableTdlsWithRemoteMacAddress(String mac, boolean enable, android.net.wifi.IBooleanListener l) { try { if (l != null) l.onResult(false); } catch (Exception e) { } }
    @Override public void enableTdls(String ip, boolean enable) {}
    @Override public void enableTdlsWithMacAddress(String mac, boolean enable) {}
    @Override public void queryAutojoinGlobal(android.net.wifi.IBooleanListener l) { try { if (l != null) l.onResult(true); } catch (Exception e) { } }
    @Override public void getChannelData(android.net.wifi.IListListener l, String pkg, android.os.Bundle extras) { try { if (l != null) l.onResult(new java.util.ArrayList<>()); } catch (Exception e) { } }
    // その場の Wi-Fi の親機（テザリング）は作れない
    @Override public int startLocalOnlyHotspot(android.net.wifi.ILocalOnlyHotspotCallback cb, String pkg, String tag, android.net.wifi.SoftApConfiguration c, android.os.Bundle extras, boolean isCalledFromSystemApi) {
        return 2;   // LocalOnlyHotspotCallback.ERROR_GENERIC（WifiManager がアプリに「失敗」を知らせる）
    }
    // 知らせの受け手の届け出（変わることが無いので覚えなくてよい）
    @Override public void addLocalOnlyConnectionStatusListener(android.net.wifi.ILocalOnlyConnectionStatusListener l, String pkg, String tag) {}
    @Override public void addSuggestionUserApprovalStatusListener(android.net.wifi.ISuggestionUserApprovalStatusListener l, String pkg) {}
    @Override public void registerSuggestionConnectionStatusListener(android.net.wifi.ISuggestionConnectionStatusListener l, String pkg, String tag) {}

    // --- step53: 機能の有無。普通の接続（2.4/5 GHz）と WPA3・OWE はある、と答える。他（Wi-Fi Direct、Passpoint など）は無し
    @Override public boolean isFeatureSupported(int f) {
        return f == WifiManager.WIFI_FEATURE_INFRA || f == 1 /* INFRA_5G */ || f == WifiManager.WIFI_FEATURE_WPA3_SAE || f == WifiManager.WIFI_FEATURE_OWE;
    }
    // 保存したネットワーク・周りのアクセスポイントは見えない（アプリには見せないのが本物の Android 10 以降の普通）
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice getConfiguredNetworks(String pkg, String tag, boolean all) { return com.android.wifi.x.com.android.modules.utils.ParceledListSlice.emptyList(); }
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice getScanResults(String pkg, String tag) { return com.android.wifi.x.com.android.modules.utils.ParceledListSlice.emptyList(); }
    @Override public boolean removeNonCallerConfiguredNetworks(String pkg) { return false; }
    @Override public android.net.wifi.WifiManager.AddNetworkResult addOrUpdateNetworkPrivileged(android.net.wifi.WifiConfiguration c, String pkg) {
        return new android.net.wifi.WifiManager.AddNetworkResult(android.net.wifi.WifiManager.AddNetworkResult.STATUS_ADD_WIFI_CONFIG_FAILURE, -1);
    }
    // Passpoint（自動でつながる公衆 Wi-Fi）は無し
    @Override public boolean isWifiPasspointEnabled() { return false; }
    @Override public boolean addOrUpdatePasspointConfiguration(android.net.wifi.hotspot2.PasspointConfiguration c, String pkg) { return false; }
    @Override public boolean removePasspointConfiguration(String fqdn, String pkg) { return false; }
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice<android.net.wifi.hotspot2.PasspointConfiguration> getPasspointConfigurations(String pkg) { return com.android.wifi.x.com.android.modules.utils.ParceledListSlice.emptyList(); }
    @Override public void flushPasspointAnqpCache(String pkg) {}
    @Override public void allowAutojoinGlobal(boolean on, String pkg, android.os.Bundle extras) {}
    @Override public boolean isPnoSupported() { return false; }
    @Override public boolean isAutoWakeupEnabled() { return false; }
    @Override public boolean isCarrierNetworkOffloadEnabled(int subId, boolean merged) { return false; }
    @Override public int getStaConcurrencyForMultiInternetMode() { return 0; }
    @Override public java.util.List<android.net.wifi.WifiAvailableChannel> getUsableChannels(int band, int mode, int filter, String pkg, android.os.Bundle extras) { return new java.util.ArrayList<>(); }
    // 新しい回線を作る影響の問い合わせ: 作れないので「作れない」と知らせる
    @Override public void reportCreateInterfaceImpact(String pkg, int type, boolean ok, android.net.wifi.IInterfaceCreationInfoCallback cb) {
        if (cb != null) try { cb.onResults(false, new int[0], new String[0]); } catch (Exception e) { }
    }
    // ---------------- step56k ----------------
    // 一斉送信（マルチキャスト）を受ける印。本物は CHANGE_WIFI_MULTICAST_STATE が要る。数えるだけ（受ける・受けないは iPad の通信の仕組みが決める）
    private final java.util.HashMap<android.os.IBinder, String> mcast56k = new java.util.HashMap<>();
    @Override public void acquireMulticastLock(android.os.IBinder b, String tag, String pkg, String attr) {
        DefHit.need("WifiService.acquireMulticastLock", "android.permission.CHANGE_WIFI_MULTICAST_STATE");
        if (b != null) synchronized (mcast56k) { mcast56k.put(b, tag); }
    }
    @Override public void releaseMulticastLock(android.os.IBinder b, String tag) {
        DefHit.need("WifiService.releaseMulticastLock", "android.permission.CHANGE_WIFI_MULTICAST_STATE");
        if (b != null) synchronized (mcast56k) { mcast56k.remove(b); }
    }
    @Override public boolean isMulticastEnabled() {
        DefHit.need("WifiService.isMulticastEnabled", "android.permission.ACCESS_WIFI_STATE");
        synchronized (mcast56k) { return !mcast56k.isEmpty(); }
    }
    // 電力の記録: 本物は記録が無ければ null を渡す
    @Override public void getWifiActivityEnergyInfoAsync(android.net.wifi.IOnWifiActivityEnergyInfoListener l) {
        DefHit.need("WifiService.getWifiActivityEnergyInfoAsync", "android.permission.ACCESS_WIFI_STATE");
        if (l != null) try { l.onWifiActivityEnergyInfo(null); } catch (Exception e) { }
    }
    // テザリング（親機）は切
    @Override public int getWifiApEnabledState() {
        DefHit.need("WifiService.getWifiApEnabledState", "android.permission.ACCESS_WIFI_STATE");
        return WifiManager.WIFI_AP_STATE_DISABLED;
    }
    @Override public void queryD2dAllowedWhenInfraStaDisabled(android.net.wifi.IBooleanListener l) {
        DefHit.need("WifiService.queryD2dAllowedWhenInfraStaDisabled", "android.permission.ACCESS_WIFI_STATE");
        if (l != null) try { l.onResult(false); } catch (Exception e) { }
    }
}
