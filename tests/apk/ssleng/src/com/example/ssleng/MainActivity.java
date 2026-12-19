package com.example.ssleng;
import android.app.Activity; import android.os.Bundle; import android.util.Log;
import java.io.*; import java.net.*; import java.nio.ByteBuffer;
import javax.net.ssl.*;
public class MainActivity extends Activity {
  static void log(String s) { Log.i("SE", s); }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    new Thread(() -> {
      run("default", null, null);
      run("tls12", new String[]{"TLSv1.2"}, null);
      run("chacha13", new String[]{"TLSv1.3"}, new String[]{"TLS_CHACHA20_POLY1305_SHA256"});
      run("chacha12", new String[]{"TLSv1.2"}, new String[]{"TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256", "TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256"});
      try { SSLEngine e = SSLContext.getDefault().createSSLEngine(); e.setUseClientMode(false); e.beginHandshake(); log("server: no error?"); }
      catch (Throwable t) { log("server: refused " + t.getClass().getSimpleName()); }
      log("SE: done");
    }).start();
  }
  static void run(String tag, String[] protos, String[] suites) {
    String host = "github.com"; long t0 = System.nanoTime();
    try (Socket s = new Socket()) {
      s.connect(new InetSocketAddress(host, 443), 15000); s.setSoTimeout(20000);
      InputStream in = s.getInputStream(); OutputStream out = s.getOutputStream();
      SSLEngine e = SSLContext.getDefault().createSSLEngine(host, 443);
      e.setUseClientMode(true);
      SSLParameters p = e.getSSLParameters(); p.setEndpointIdentificationAlgorithm("HTTPS");
      try { p.setApplicationProtocols(new String[]{"http/1.1"}); } catch (Throwable t) { log(tag + " alpn api " + t); }
      if (protos != null) p.setProtocols(protos);
      if (suites != null) p.setCipherSuites(suites);
      e.setSSLParameters(p);
      SSLSession ss = e.getSession();
      ByteBuffer app = ByteBuffer.allocate(ss.getApplicationBufferSize());
      ByteBuffer net = ByteBuffer.allocate(ss.getPacketBufferSize()); net.flip();
      ByteBuffer outNet = ByteBuffer.allocate(ss.getPacketBufferSize());
      ByteBuffer empty = ByteBuffer.allocate(0);
      e.beginHandshake();
      int loops = 0; boolean finished = false;
      while (!finished && loops++ < 200) {
        SSLEngineResult.HandshakeStatus hs = e.getHandshakeStatus();
        if (hs == SSLEngineResult.HandshakeStatus.NEED_WRAP) {
          outNet.clear(); SSLEngineResult r = e.wrap(empty, outNet); outNet.flip(); out.write(outNet.array(), 0, outNet.limit());
          if (r.getHandshakeStatus() == SSLEngineResult.HandshakeStatus.FINISHED) finished = true;
        } else if (hs == SSLEngineResult.HandshakeStatus.NEED_UNWRAP) {
          app.clear(); SSLEngineResult r = e.unwrap(net, app);
          if (r.getStatus() == SSLEngineResult.Status.BUFFER_UNDERFLOW) { net = fill(in, net); continue; }
          if (r.getHandshakeStatus() == SSLEngineResult.HandshakeStatus.FINISHED) finished = true;
        } else if (hs == SSLEngineResult.HandshakeStatus.NEED_TASK) {
          Runnable t; while ((t = e.getDelegatedTask()) != null) t.run();
        } else if (hs == SSLEngineResult.HandshakeStatus.NOT_HANDSHAKING) { finished = true; }
      }
      SSLSession se = e.getSession();
      log(tag + " handshake " + (System.nanoTime() - t0) / 1000000 + "ms ok=" + finished + " proto=" + se.getProtocol() + " suite=" + se.getCipherSuite() + " alpn=" + e.getApplicationProtocol()
          + " peer=" + ((java.security.cert.X509Certificate) se.getPeerCertificates()[0]).getSubjectX500Principal().getName().replaceAll(",.*", ""));
      byte[] req = ("GET /robots.txt HTTP/1.1\r\nHost: " + host + "\r\nConnection: close\r\nUser-Agent: ssleng\r\n\r\n").getBytes("ISO-8859-1");
      outNet.clear(); e.wrap(ByteBuffer.wrap(req), outNet); outNet.flip(); out.write(outNet.array(), 0, outNet.limit());
      StringBuilder resp = new StringBuilder(); int total = 0;
      while (loops++ < 400 && total < 4000) {
        app.clear(); SSLEngineResult r = e.unwrap(net, app);
        if (r.getStatus() == SSLEngineResult.Status.BUFFER_UNDERFLOW) { ByteBuffer n2 = fill(in, net); if (n2 == null) break; net = n2; continue; }
        if (r.getStatus() == SSLEngineResult.Status.CLOSED) break;
        app.flip(); total += app.remaining(); if (resp.length() < 200) resp.append(new String(app.array(), 0, app.limit(), "ISO-8859-1"));
      }
      String first = resp.toString(); int nl = first.indexOf('\r'); if (nl > 0) first = first.substring(0, nl);
      log(tag + " response first line: " + first + " (" + total + " bytes)");
      e.closeOutbound(); outNet.clear(); e.wrap(empty, outNet);
    } catch (Throwable t) { log(tag + " FAILED " + t); for (StackTraceElement st : t.getStackTrace()) { if (st.getClassName().startsWith("dexvm")) { log("  at " + st); } } }
  }
  static ByteBuffer fill(InputStream in, ByteBuffer net) throws IOException {
    byte[] tmp = new byte[16384]; int n = in.read(tmp); if (n < 0) return null;
    ByteBuffer nb = ByteBuffer.allocate(net.remaining() + n); nb.put(net); nb.put(tmp, 0, n); nb.flip(); return nb;
  }
}
