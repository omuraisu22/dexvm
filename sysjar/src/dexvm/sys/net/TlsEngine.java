package dexvm.sys.net;

import java.nio.ByteBuffer;
import javax.net.ssl.SSLEngine;
import javax.net.ssl.SSLEngineResult;
import javax.net.ssl.SSLEngineResult.HandshakeStatus;
import javax.net.ssl.SSLEngineResult.Status;
import javax.net.ssl.SSLException;
import javax.net.ssl.SSLParameters;
import javax.net.ssl.SSLSession;

/**
 * SSLContext.createSSLEngine の中身（本物は Conscrypt の ConscryptEngine）。お客さん側だけ。
 * 暗号の取り決めと記録の暗号は TlsClient（Java）、相手の証明書の確かめは iPad（Sys.tlsVerify）。
 * 重い計算はその場でする（getDelegatedTask はいつも null）。
 */
public final class TlsEngine extends SSLEngine {
    private String[] protocols = TlsSocket.PROTOS.clone();
    private String[] suites = TlsClient.SUPPORTED_SUITES.clone();
    private String[] alpn;
    private String sniHost;
    private String endpointId;
    private final javax.net.ssl.X509TrustManager appTrust;
    private TlsClient c;
    private boolean finishedReported, serverModeAsked;
    private TlsSession session;
    private SSLException failure;

    TlsEngine(String host, int port, javax.net.ssl.X509TrustManager appTrust) {
        super(host, port);
        this.appTrust = appTrust;
    }

    private TlsClient client() {
        if (c == null) {
            String h = sniHost != null ? sniHost : getPeerHost();
            c = new TlsClient(this, h, getPeerPort(), protocols, suites, alpn, appTrust);
        }
        return c;
    }

    @Override public synchronized void beginHandshake() throws SSLException {
        if (serverModeAsked) throw new SSLException("DexVM: サーバー側の TLS（SSLEngine）は使えません");
        if (failure != null) throw failure;
        TlsClient t = client();
        if (t.done()) return;   // 握手のやり直しはしない
        try { t.start(); } catch (SSLException e) { failure = e; throw e; }
    }

    private HandshakeStatus hs() {
        if (c == null) return HandshakeStatus.NOT_HANDSHAKING;
        if (!c.out.isEmpty()) return HandshakeStatus.NEED_WRAP;
        if (c.handshaking() && !c.done() && failure == null && c.waitingForPeer()) return HandshakeStatus.NEED_UNWRAP;
        if (c.outboundClosed && !c.inboundClosed && c.waitingForPeer() && failure == null) return HandshakeStatus.NEED_UNWRAP;
        return HandshakeStatus.NOT_HANDSHAKING;
    }
    @Override public synchronized HandshakeStatus getHandshakeStatus() { return hs(); }

    /** 結果の握手の状態。握手が今終わったら一度だけ FINISHED */
    private HandshakeStatus resultHs() {
        HandshakeStatus h = hs();
        if (c != null && c.done() && c.out.isEmpty() && !finishedReported) {
            finishedReported = true;
            session = new TlsSession(c.host, getPeerPort(), c.verifiedChain, c.protocol(), TlsClient.suiteName(c.suite));
            return HandshakeStatus.FINISHED;
        }
        return h;
    }

    @Override public synchronized SSLEngineResult wrap(ByteBuffer[] srcs, int off, int len, ByteBuffer dst) throws SSLException {
        if (srcs == null || dst == null) throw new IllegalArgumentException("null buffer");
        if (dst.isReadOnly()) throw new java.nio.ReadOnlyBufferException();
        if (serverModeAsked) throw new SSLException("DexVM: サーバー側の TLS（SSLEngine）は使えません");
        TlsClient t = client();
        if (failure == null && !t.outboundClosed) {
            try { t.start(); } catch (SSLException e) { failure = e; throw e; }
        }
        // まず送る物が溜まっていれば、それを 1 つ
        if (!t.out.isEmpty()) {
            byte[] r = t.out.peek();
            if (dst.remaining() < r.length) return new SSLEngineResult(Status.BUFFER_OVERFLOW, hs(), 0, 0);
            t.out.poll(); dst.put(r);
            return new SSLEngineResult(isOutboundDone() ? Status.CLOSED : Status.OK, resultHs(), 0, r.length);
        }
        if (t.outboundClosed || failure != null) return new SSLEngineResult(Status.CLOSED, resultHs(), 0, 0);
        if (!t.done()) return new SSLEngineResult(Status.OK, resultHs(), 0, 0);
        // アプリのデータを 1 つの記録に
        long have = 0;
        for (int i = off; i < off + len; i++) have += srcs[i].remaining();
        if (have == 0) return new SSLEngineResult(Status.OK, resultHs(), 0, 0);
        int room = dst.remaining() - t.overhead();
        if (room <= 0) return new SSLEngineResult(Status.BUFFER_OVERFLOW, hs(), 0, 0);
        int n = (int) Math.min(Math.min(have, TlsClient.MAX_PLAIN), room);
        byte[] data = new byte[n];
        int got = 0;
        for (int i = off; i < off + len && got < n; i++) {
            int k = Math.min(srcs[i].remaining(), n - got);
            srcs[i].get(data, got, k); got += k;
        }
        t.sendRecord(TlsClient.CT_APP, data, 0, n);
        byte[] r = t.out.poll();
        dst.put(r);
        return new SSLEngineResult(Status.OK, resultHs(), n, r.length);
    }

    @Override public synchronized SSLEngineResult unwrap(ByteBuffer src, ByteBuffer[] dsts, int off, int len) throws SSLException {
        if (src == null || dsts == null) throw new IllegalArgumentException("null buffer");
        if (serverModeAsked) throw new SSLException("DexVM: サーバー側の TLS（SSLEngine）は使えません");
        TlsClient t = client();
        if (failure != null) throw failure;
        if (t.inboundClosed) return new SSLEngineResult(Status.CLOSED, resultHs(), 0, 0);
        if (failure == null && !t.outboundClosed) {
            try { t.start(); } catch (SSLException e) { failure = e; throw e; }
        }
        int avail = src.remaining();
        byte[] head = new byte[Math.min(5, avail)];
        src.duplicate().get(head);
        int rl = TlsClient.recordLength(head, 0, head.length);
        if (rl < 0 || avail < rl) {
            if (rl > TlsClient.MAX_PLAIN + 2048 + 5) {
                failure = new javax.net.ssl.SSLProtocolException("TLS の記録が大きすぎます（TLS でない相手かもしれません）");
                throw failure;
            }
            return new SSLEngineResult(Status.BUFFER_UNDERFLOW, hs(), 0, 0);
        }
        // アプリのデータが入りきるか（入らなければ何も読まない）
        long room = 0;
        for (int i = off; i < off + len; i++) room += dsts[i].remaining();
        if (t.done() && (head[0] & 0xff) == TlsClient.CT_APP && room < t.maxPlain(rl))
            return new SSLEngineResult(Status.BUFFER_OVERFLOW, hs(), 0, 0);
        byte[] rec = new byte[rl];
        src.get(rec);
        byte[] plain;
        try { plain = t.readRecord(rec); }
        catch (SSLException e) { failure = e; throw e; }
        int produced = 0;
        if (plain != null) {
            for (int i = off; i < off + len && produced < plain.length; i++) {
                int k = Math.min(dsts[i].remaining(), plain.length - produced);
                dsts[i].put(plain, produced, k); produced += k;
            }
        }
        if (t.inboundClosed && !t.closeSent) t.closeOutbound();   // 相手の close_notify には close_notify で答える
        Status s = t.inboundClosed ? Status.CLOSED : Status.OK;
        return new SSLEngineResult(s, resultHs(), rl, produced);
    }

    @Override public Runnable getDelegatedTask() { return null; }
    @Override public synchronized void closeInbound() throws SSLException {
        TlsClient t = client();
        boolean hadClose = t.inboundClosed;
        t.inboundClosed = true;
        closeOutbound();
        if (!hadClose && t.done()) throw new SSLException("Inbound closed before receiving peer's close_notify: possible truncation attack?");
    }
    @Override public synchronized boolean isInboundDone() { return c != null && (c.inboundClosed || failure != null); }
    @Override public synchronized void closeOutbound() { client().closeOutbound(); }
    @Override public synchronized boolean isOutboundDone() { return c != null && c.outboundClosed && c.out.isEmpty(); }

    @Override public String[] getSupportedCipherSuites() { return TlsClient.SUPPORTED_SUITES.clone(); }
    @Override public synchronized String[] getEnabledCipherSuites() { return suites.clone(); }
    @Override public synchronized void setEnabledCipherSuites(String[] s) {
        if (s == null) throw new IllegalArgumentException("suites == null");
        for (String x : s) {
            if (x == null) throw new IllegalArgumentException("suite == null");
            // 本物と同じく、知らない名前は断る（印だけの SCSV は受けて捨てる）
            if (TlsClient.suiteId(x) < 0 && !x.equals("TLS_EMPTY_RENEGOTIATION_INFO_SCSV") && !x.equals("TLS_FALLBACK_SCSV"))
                throw new IllegalArgumentException("cipher suite " + x + " is not supported.");
        }
        java.util.ArrayList<String> k = new java.util.ArrayList<>();
        for (String x : s) if (TlsClient.suiteId(x) >= 0) k.add(x);
        suites = k.toArray(new String[0]);
    }
    @Override public String[] getSupportedProtocols() { return TlsSocket.PROTOS.clone(); }
    @Override public synchronized String[] getEnabledProtocols() { return protocols.clone(); }
    @Override public synchronized void setEnabledProtocols(String[] p) {
        if (p == null) throw new IllegalArgumentException("protocols == null");
        java.util.ArrayList<String> k = new java.util.ArrayList<>();
        for (String x : p) {
            if (x == null) throw new IllegalArgumentException("protocol == null");
            if (x.equals("TLSv1.2") || x.equals("TLSv1.3")) k.add(x);
            else if (!x.equals("TLSv1") && !x.equals("TLSv1.1") && !x.equals("SSLv3")) throw new IllegalArgumentException("protocol " + x + " is not supported");
            // TLS 1.0・1.1 は本物の Android でも今は使えない（受けて、使わない）
        }
        protocols = k.toArray(new String[0]);
    }
    @Override public synchronized SSLSession getSession() {
        if (session != null) return session;
        return new TlsSession(null, -1, false);
    }
    @Override public synchronized SSLSession getHandshakeSession() {
        return c != null && c.waitingForPeer() ? new TlsSession(c.host, getPeerPort(), false) : null;
    }
    @Override public synchronized void setUseClientMode(boolean mode) { serverModeAsked = !mode; }
    @Override public synchronized boolean getUseClientMode() { return !serverModeAsked; }
    @Override public void setNeedClientAuth(boolean b) {}
    @Override public boolean getNeedClientAuth() { return false; }
    @Override public void setWantClientAuth(boolean b) {}
    @Override public boolean getWantClientAuth() { return false; }
    @Override public void setEnableSessionCreation(boolean b) {}
    @Override public boolean getEnableSessionCreation() { return true; }

    @Override public synchronized SSLParameters getSSLParameters() {
        SSLParameters p = new SSLParameters(suites.clone(), protocols.clone());
        if (alpn != null) p.setApplicationProtocols(alpn.clone());
        if (endpointId != null) p.setEndpointIdentificationAlgorithm(endpointId);
        if (sniHost != null) p.setServerNames(java.util.Collections.<javax.net.ssl.SNIServerName>singletonList(new javax.net.ssl.SNIHostName(sniHost)));
        return p;
    }
    @Override public synchronized void setSSLParameters(SSLParameters p) {
        if (p.getCipherSuites() != null) setEnabledCipherSuites(p.getCipherSuites());
        if (p.getProtocols() != null) setEnabledProtocols(p.getProtocols());
        String[] ap = p.getApplicationProtocols();
        if (ap != null) alpn = ap.length == 0 ? null : ap.clone();
        endpointId = p.getEndpointIdentificationAlgorithm();
        java.util.List<javax.net.ssl.SNIServerName> sn = p.getServerNames();
        if (sn != null) for (javax.net.ssl.SNIServerName n : sn) if (n instanceof javax.net.ssl.SNIHostName) sniHost = ((javax.net.ssl.SNIHostName) n).getAsciiName();
        if (p.getNeedClientAuth() || p.getWantClientAuth()) { /* お客さん側なので関係しない */ }
    }
    @Override public synchronized String getApplicationProtocol() {
        if (c == null || !c.done()) return null;
        return c.selectedAlpn == null ? "" : c.selectedAlpn;
    }
    @Override public synchronized String getHandshakeApplicationProtocol() { return c == null ? null : c.selectedAlpn; }
    @Override public String toString() { return "TlsEngine[" + getPeerHost() + ":" + getPeerPort() + "]"; }
}
