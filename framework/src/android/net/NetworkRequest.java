package android.net;
public class NetworkRequest {
    public NetworkRequest() {}
    public boolean hasCapability(int c) { return true; }
    public boolean hasTransport(int t) { return true; }
    public static class Builder {
        public Builder() {}
        public Builder addCapability(int c) { return this; }
        public Builder removeCapability(int c) { return this; }
        public Builder addTransportType(int t) { return this; }
        public Builder removeTransportType(int t) { return this; }
        public Builder clearCapabilities() { return this; }
        public Builder setIncludeOtherUidNetworks(boolean b) { return this; }
        public NetworkRequest build() { return new NetworkRequest(); }
    }
}
