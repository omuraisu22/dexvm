package android.net;
public class Network implements android.os.Parcelable {
    public Network() {}
    public long getNetworkHandle() { return 100; }
    public java.net.InetAddress[] getAllByName(String h) throws java.net.UnknownHostException { return java.net.InetAddress.getAllByName(h); }
    public java.net.InetAddress getByName(String h) throws java.net.UnknownHostException { return java.net.InetAddress.getByName(h); }
    public javax.net.SocketFactory getSocketFactory() { return javax.net.SocketFactory.getDefault(); }
    public java.net.URLConnection openConnection(java.net.URL u) throws java.io.IOException { return u.openConnection(); }
    public int hashCode() { return 100; }
    public boolean equals(Object o) { return o instanceof Network; }
    public String toString() { return "100"; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
