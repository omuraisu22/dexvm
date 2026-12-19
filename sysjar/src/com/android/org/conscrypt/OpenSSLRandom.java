package com.android.org.conscrypt;

import java.security.SecureRandomSpi;

/** 本物の Conscrypt の OpenSSLRandom（BoringSSL の RAND_bytes）の代わり。乱数は端末の暗号の乱数（Swift の getentropy）から */
public final class OpenSSLRandom extends SecureRandomSpi implements java.io.Serializable {
    private static final long serialVersionUID = 8506210602917522861L;
    @Override protected void engineSetSeed(byte[] seed) { }
    @Override protected void engineNextBytes(byte[] bytes) { dexvm.sys.Sys.randomBytes(bytes); }
    @Override protected byte[] engineGenerateSeed(int numBytes) { byte[] b = new byte[numBytes]; dexvm.sys.Sys.randomBytes(b); return b; }
}
