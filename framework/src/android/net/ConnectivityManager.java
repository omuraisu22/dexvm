package android.net;
/** ネットはいつも「つながっている（Wi-Fi・従量でない）」 */
public class ConnectivityManager {
    public static final String CONNECTIVITY_ACTION = "android.net.conn.CONNECTIVITY_CHANGE", EXTRA_NO_CONNECTIVITY = "noConnectivity";
    public static final int TYPE_MOBILE = 0, TYPE_WIFI = 1, TYPE_ETHERNET = 9, TYPE_NONE = -1;
    public static final int RESTRICT_BACKGROUND_STATUS_DISABLED = 1;
    private final Network net = new Network();
    public ConnectivityManager() {}
    public NetworkInfo getActiveNetworkInfo() { return new NetworkInfo(); }
    public NetworkInfo getNetworkInfo(int t) { return t == TYPE_WIFI ? new NetworkInfo() : null; }
    public NetworkInfo getNetworkInfo(Network n) { return new NetworkInfo(); }
    public NetworkInfo[] getAllNetworkInfo() { return new NetworkInfo[] { new NetworkInfo() }; }
    public Network getActiveNetwork() { return net; }
    public Network[] getAllNetworks() { return new Network[] { net }; }
    public NetworkCapabilities getNetworkCapabilities(Network n) { return new NetworkCapabilities(); }
    public LinkProperties getLinkProperties(Network n) { return null; }
    public boolean isActiveNetworkMetered() { return false; }
    public int getRestrictBackgroundStatus() { return RESTRICT_BACKGROUND_STATUS_DISABLED; }
    public boolean bindProcessToNetwork(Network n) { return true; }
    public Network getBoundNetworkForProcess() { return null; }
    public void registerNetworkCallback(NetworkRequest r, NetworkCallback c) { fire(c); }
    public void registerNetworkCallback(NetworkRequest r, NetworkCallback c, android.os.Handler h) { fire(c); }
    public void registerDefaultNetworkCallback(NetworkCallback c) { fire(c); }
    public void registerDefaultNetworkCallback(NetworkCallback c, android.os.Handler h) { fire(c); }
    public void requestNetwork(NetworkRequest r, NetworkCallback c) { fire(c); }
    public void unregisterNetworkCallback(NetworkCallback c) {}
    private void fire(final NetworkCallback c) {
        new android.os.Handler(android.os.Looper.getMainLooper()).post(new Runnable() { public void run() {
            c.onAvailable(net); c.onCapabilitiesChanged(net, new NetworkCapabilities());
        } });
    }
    public static class NetworkCallback {
        public NetworkCallback() {}
        public NetworkCallback(int flags) {}
        public void onAvailable(Network n) {}
        public void onLosing(Network n, int ms) {}
        public void onLost(Network n) {}
        public void onUnavailable() {}
        public void onCapabilitiesChanged(Network n, NetworkCapabilities c) {}
        public void onLinkPropertiesChanged(Network n, LinkProperties p) {}
        public void onBlockedStatusChanged(Network n, boolean b) {}
    }
}
