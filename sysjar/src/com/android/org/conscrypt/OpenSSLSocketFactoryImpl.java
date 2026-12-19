package com.android.org.conscrypt;

/**
 * 本物の Android では security.properties の ssl.SocketFactory.provider がこのクラスを指し、
 * SSLSocketFactory.getDefault() がこれを作る（中身は BoringSSL）。DexVM は同じ名前で、暗号を iPad に頼む dexvm.sys.net の物を出す。
 */
public class OpenSSLSocketFactoryImpl extends dexvm.sys.net.TlsSocketFactory {
    public OpenSSLSocketFactoryImpl() {}
}
