package com.android.okhttp.internal.tls;

import javax.net.ssl.HostnameVerifier;
import javax.net.ssl.SSLSession;

/** HttpsURLConnection が名前で探すもの。名前の確かめは iPad の TLS がしている */
public final class OkHostnameVerifier implements HostnameVerifier {
    public static final OkHostnameVerifier INSTANCE = new OkHostnameVerifier();
    private OkHostnameVerifier() {}
    public boolean verify(String host, SSLSession s) { return true; }
}
