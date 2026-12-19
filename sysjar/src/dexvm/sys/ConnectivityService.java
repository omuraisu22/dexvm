package dexvm.sys;

import android.net.ConnectivityManager;
import android.net.IConnectivityManager;
import android.net.LinkAddress;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkInfo;
import android.net.NetworkRequest;
import android.os.Bundle;
import android.os.IBinder;
import android.os.Message;
import android.os.Messenger;

/**
 * 本物の ConnectivityService（"connectivity"）の代わり。
 * 本当の通信は iPad（DexVMNet）がするので、アプリには「Wi-Fi が 1 つつながっていて、インターネットに出られる」と見せる。
 * 本物と同じく、NetworkCallback には Messenger で CALLBACK_AVAILABLE を送る。
 */
public abstract class ConnectivityService extends ConnectivityServiceDefaults {
    @Override public long getEnabledConnectivityManagerFeatures() { return 0; }

    static final int NET_ID = 100;
    private static int nextRequestId = 1;
    /** 登録中の要求 → 知らせる先 */
    private final java.util.HashMap<NetworkRequest, Messenger> requests = new java.util.HashMap<>();

    static Network network() { return new Network(NET_ID); }

    static NetworkCapabilities caps() {
        NetworkCapabilities nc = new NetworkCapabilities();
        nc.addTransportType(NetworkCapabilities.TRANSPORT_WIFI);
        int[] cs = { NetworkCapabilities.NET_CAPABILITY_INTERNET, NetworkCapabilities.NET_CAPABILITY_NOT_RESTRICTED,
                NetworkCapabilities.NET_CAPABILITY_TRUSTED, NetworkCapabilities.NET_CAPABILITY_NOT_VPN,
                NetworkCapabilities.NET_CAPABILITY_VALIDATED, NetworkCapabilities.NET_CAPABILITY_NOT_ROAMING,
                NetworkCapabilities.NET_CAPABILITY_NOT_CONGESTED, NetworkCapabilities.NET_CAPABILITY_NOT_SUSPENDED,
                NetworkCapabilities.NET_CAPABILITY_NOT_METERED };
        for (int c : cs) { try { nc.addCapability(c); } catch (RuntimeException e) {} }
        nc.setLinkDownstreamBandwidthKbps(100000);
        nc.setLinkUpstreamBandwidthKbps(50000);
        return nc;
    }

    static LinkProperties link() {
        LinkProperties lp = new LinkProperties();
        lp.setInterfaceName("wlan0");
        try {
            lp.addLinkAddress(new LinkAddress(java.net.InetAddress.getByAddress(new byte[] { (byte) 192, (byte) 168, 1, 2 }), 24));
            lp.addDnsServer(java.net.InetAddress.getByAddress(new byte[] { 1, 1, 1, 1 }));
        } catch (java.net.UnknownHostException e) {}
        return lp;
    }

    static NetworkInfo info() {
        NetworkInfo ni = new NetworkInfo(ConnectivityManager.TYPE_WIFI, 0, "WIFI", "");
        ni.setDetailedState(NetworkInfo.DetailedState.CONNECTED, null, null);
        ni.setIsAvailable(true);
        return ni;
    }

    // ---- 今のネットワーク ----
    @Override public Network getActiveNetwork() { return network(); }
    @Override public Network getActiveNetworkForUid(int uid, boolean ignoreBlocked) { return network(); }
    @Override public NetworkInfo getActiveNetworkInfo() { return info(); }
    @Override public NetworkInfo getActiveNetworkInfoForUid(int uid, boolean ignoreBlocked) { return info(); }
    @Override public NetworkInfo getNetworkInfoForUid(Network n, int uid, boolean ignoreBlocked) { return mine(n) ? info() : null; }
    @Override public NetworkInfo getNetworkInfo(int type) { return type == ConnectivityManager.TYPE_WIFI ? info() : null; }
    @Override public NetworkInfo[] getAllNetworkInfo() { return new NetworkInfo[] { info() }; }
    @Override public Network getNetworkForType(int type) { return type == ConnectivityManager.TYPE_WIFI ? network() : null; }
    @Override public Network[] getAllNetworks() { return new Network[] { network() }; }
    @Override public NetworkCapabilities getNetworkCapabilities(Network n, String pkg, String feature) { return mine(n) ? caps() : null; }
    @Override public NetworkCapabilities[] getDefaultNetworkCapabilitiesForUser(int user, String pkg, String feature) { return new NetworkCapabilities[] { caps() }; }
    @Override public LinkProperties getActiveLinkProperties() { return link(); }
    @Override public LinkProperties getLinkProperties(Network n) { return mine(n) ? link() : null; }
    @Override public LinkProperties getLinkPropertiesForType(int type) { return type == ConnectivityManager.TYPE_WIFI ? link() : null; }
    @Override public boolean isActiveNetworkMetered() { return false; }
    @Override public int getRestrictBackgroundStatusByCaller() { return ConnectivityManager.RESTRICT_BACKGROUND_STATUS_DISABLED; }
    @Override public android.net.ProxyInfo getProxyForNetwork(Network n) { return null; }
    @Override public android.net.ProxyInfo getGlobalProxy() { return null; }

    private static boolean mine(Network n) { return n == null || n.getNetId() == NET_ID; }

    // ---- NetworkCallback ----
    @Override public NetworkRequest requestNetwork(int asUid, NetworkCapabilities need, int reqType, Messenger messenger,
            int timeoutSec, IBinder binder, int legacyType, int callbackFlags, String pkg, String feature, int declaredMethods) {
        return register(need, type(reqType, NetworkRequest.Type.REQUEST), legacyType, messenger);
    }
    @Override public NetworkRequest listenForNetwork(NetworkCapabilities need, Messenger messenger, IBinder binder,
            int callbackFlags, String pkg, String feature, int declaredMethods) {
        return register(need, NetworkRequest.Type.LISTEN, ConnectivityManager.TYPE_NONE, messenger);
    }
    @Override public void releaseNetworkRequest(NetworkRequest r) { requests.remove(r); }
    @Override public void pendingListenForNetwork(NetworkCapabilities need, android.app.PendingIntent op, String pkg, String feature) {}
    @Override public NetworkRequest pendingRequestForNetwork(NetworkCapabilities need, android.app.PendingIntent op, String pkg, String feature) {
        return new NetworkRequest(need != null ? need : caps(), ConnectivityManager.TYPE_NONE, nextRequestId++, NetworkRequest.Type.REQUEST);
    }

    private static NetworkRequest.Type type(int i, NetworkRequest.Type dflt) {
        NetworkRequest.Type[] all = NetworkRequest.Type.values();
        return i >= 0 && i < all.length ? all[i] : dflt;
    }

    private NetworkRequest register(NetworkCapabilities need, NetworkRequest.Type t, int legacyType, Messenger messenger) {
        // 既定のネットワークを追う（registerDefaultNetworkCallback）ときは need が無い
        NetworkCapabilities nc = need != null ? new NetworkCapabilities(need) : new NetworkCapabilities();
        NetworkRequest r = new NetworkRequest(nc, legacyType, nextRequestId++, t);
        if (messenger != null) requests.put(r, messenger);
        boolean ok = true;
        if (need != null) { try { ok = need.satisfiedByNetworkCapabilities(caps()); } catch (RuntimeException e) { ok = true; } }
        if (ok && messenger != null) available(r, messenger);
        return r;
    }

    /** 本物の callCallbackForRequest(CALLBACK_AVAILABLE)：Bundle にクラスの短い名前で入れる */
    private static void available(NetworkRequest r, Messenger m) {
        Message msg = Message.obtain();
        msg.what = ConnectivityManager.CALLBACK_AVAILABLE;
        msg.arg1 = 0;   // 止められていない（blockedReasons）
        Bundle b = new Bundle();
        b.putParcelable(NetworkRequest.class.getSimpleName(), new NetworkRequest(r));
        b.putParcelable(Network.class.getSimpleName(), network());
        b.putParcelable(NetworkCapabilities.class.getSimpleName(), caps());
        b.putParcelable(LinkProperties.class.getSimpleName(), link());
        msg.setData(b);
        try { m.send(msg); } catch (android.os.RemoteException e) { Sys.log("connectivity: 知らせられない " + e); }
    }
    @Override public boolean isDefaultNetworkActive() { return true; }
    // Wi-Fi（1）と携帯の回線（0）はあることにする
    @Override public boolean isNetworkSupported(int type) { return type == 0 || type == 1; }

    // ---- step49: 残り（テザリングは無い・回線は Wi-Fi 1 本） ----
    @Override public String[] getTetherableIfaces() { return new String[0]; }
    @Override public String[] getTetheredIfaces() { return new String[0]; }
    @Override public String[] getTetheringErroredIfaces() { return new String[0]; }
    @Override public String[] getTetherableUsbRegexs() { return new String[0]; }
    @Override public String[] getTetherableWifiRegexs() { return new String[0]; }
    @Override public int getLastTetherError(String iface) { return 0; }
    @Override public int getMultipathPreference(android.net.Network n) { return 0; }
    @Override public int getRestoreDefaultNetworkDelay(int type) { return 0; }
    @Override public boolean shouldAvoidBadWifi() { return true; }
    @Override public boolean requestBandwidthUpdate(android.net.Network n) { return mine(n); }
    @Override public boolean requestRouteToHostAddress(int type, byte[] addr, String pkg, String feature) { return type == 1; }
    @Override public String getCaptivePortalServerUrl() { return "https://connectivitycheck.gstatic.com/generate_204"; }
    @Override public int[] getSupportedKeepalives() { return new int[0]; }
    @Override public boolean getFirewallChainEnabled(int chain) { return false; }
    @Override public int getUidFirewallRule(int chain, int uid) { return 0; }
    @Override public android.net.LinkProperties getRedactedLinkPropertiesForPackage(android.net.LinkProperties lp, int uid, String pkg, String feature) { return lp; }
    @Override public NetworkCapabilities getRedactedNetworkCapabilitiesForPackage(NetworkCapabilities nc, int uid, String pkg, String feature) { return nc; }

    // --- step53: 通信が活発になった知らせは出さない（電波の状態を見る仕組みが無い）
    @Override public void registerNetworkActivityListener(android.net.connectivity.android.net.INetworkActivityListener l) {}
    @Override public void unregisterNetworkActivityListener(android.net.connectivity.android.net.INetworkActivityListener l) {}
    // どのアプリの接続か調べる表が無いので、本物で「分からない」時と同じ -1（Process.INVALID_UID）
    @Override public int getConnectionOwnerUid(android.net.connectivity.android.net.ConnectionInfo c) { return -1; }
    // つながり具合の報告は受け取るだけ（作り直す回線が無い）
    @Override public void reportNetworkConnectivity(android.net.Network n, boolean ok) {}
    // 監視リストは無い（本物でも設定が無ければ null）
    @Override public byte[] getNetworkWatchlistConfigHash() { return null; }
    // --- step56k: 通信を保つための合図（NAT-T keepalive）。本物は機器（Wi-Fi チップ）が引き受けられない時に ERROR_UNSUPPORTED を返す
    @Override public void startNattKeepaliveWithFd(android.net.Network network, android.os.ParcelFileDescriptor pfd, int resourceId, int intervalSeconds,
            android.net.connectivity.android.net.ISocketKeepaliveCallback cb, String srcAddr, String dstAddr, boolean automaticOnOffKeepalives, android.net.Network underpinned) {
        if (cb != null) try { cb.onError(android.net.SocketKeepalive.ERROR_UNSUPPORTED); } catch (Exception e) { }
    }
}
