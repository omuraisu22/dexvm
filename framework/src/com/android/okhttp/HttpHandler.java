package com.android.okhttp;

import java.io.IOException;
import java.net.Proxy;
import java.net.URL;
import java.net.URLConnection;
import java.net.URLStreamHandler;

/** URL("http://…").openConnection() の中身（libcore が名前で探す）→ dexvm.net.HttpConn */
public class HttpHandler extends URLStreamHandler {
    public HttpHandler() {}
    @Override protected URLConnection openConnection(URL u) throws IOException { return new dexvm.net.HttpConn(u); }
    @Override protected URLConnection openConnection(URL u, Proxy p) throws IOException { return new dexvm.net.HttpConn(u); }
    @Override protected int getDefaultPort() { return 80; }
}
