package dexvm.sys.net;

import java.security.KeyManagementException;
import java.security.SecureRandom;
import javax.net.ssl.KeyManager;
import javax.net.ssl.SSLContextSpi;
import javax.net.ssl.SSLEngine;
import javax.net.ssl.SSLParameters;
import javax.net.ssl.SSLServerSocketFactory;
import javax.net.ssl.SSLSessionContext;
import javax.net.ssl.SSLSocketFactory;
import javax.net.ssl.TrustManager;

/** SSLContext "TLS"・"Default" など（本物では Conscrypt の OpenSSLContextImpl） */
public class TlsContext extends SSLContextSpi {
    public TlsContext() {}
    /** アプリが渡した証明書の確かめ役（SSLEngine で iPad の確かめのあとに足して呼ぶ。SSLSocket は iPad の確かめだけ: 前と同じ） */
    private javax.net.ssl.X509TrustManager appTrust;
    @Override protected void engineInit(KeyManager[] km, TrustManager[] tm, SecureRandom sr) throws KeyManagementException {
        appTrust = null;
        if (tm != null) for (TrustManager t : tm) if (t instanceof javax.net.ssl.X509TrustManager) { appTrust = (javax.net.ssl.X509TrustManager) t; break; }
    }
    @Override protected SSLSocketFactory engineGetSocketFactory() { return new TlsSocketFactory(); }
    @Override protected SSLServerSocketFactory engineGetServerSocketFactory() {
        throw new UnsupportedOperationException("DexVM: サーバー側の https は使えません");
    }
    @Override protected SSLEngine engineCreateSSLEngine() { return new TlsEngine(null, -1, appTrust); }
    @Override protected SSLEngine engineCreateSSLEngine(String host, int port) { return new TlsEngine(host, port, appTrust); }
    @Override protected SSLSessionContext engineGetServerSessionContext() { return null; }
    @Override protected SSLSessionContext engineGetClientSessionContext() { return null; }
    @Override protected SSLParameters engineGetDefaultSSLParameters() { return new SSLParameters(TlsSocket.SUITES.clone(), TlsSocket.PROTOS.clone()); }
    @Override protected SSLParameters engineGetSupportedSSLParameters() { return new SSLParameters(TlsSocket.SUITES.clone(), TlsSocket.PROTOS.clone()); }
}
