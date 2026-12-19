package dexvm.sys.net;

import com.android.org.bouncycastle.asn1.x9.X9ECParameters;
import com.android.org.bouncycastle.crypto.ec.CustomNamedCurves;
import com.android.org.bouncycastle.crypto.engines.AESEngine;
import com.android.org.bouncycastle.crypto.modes.GCMBlockCipher;
import com.android.org.bouncycastle.crypto.params.AEADParameters;
import com.android.org.bouncycastle.crypto.params.KeyParameter;
import java.io.ByteArrayOutputStream;
import java.math.BigInteger;
import java.security.MessageDigest;
import java.security.PublicKey;
import java.security.SecureRandom;
import java.security.cert.X509Certificate;
import java.security.interfaces.RSAPublicKey;
import java.util.ArrayDeque;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import javax.net.ssl.SSLException;
import javax.net.ssl.SSLHandshakeException;
import javax.net.ssl.SSLProtocolException;

/**
 * Java で書いた https（TLS 1.3 と 1.2）の「お客さん側」。SSLEngine（TlsEngine）の中身。
 * SSLSocket（TlsSocket）は iPad の Network.framework が暗号をするが、SSLEngine はアプリが自分で送り受けするバイト列を
 * 暗号にする形なので、iPad の接続に任せられない。そこで暗号の取り決め（握手）と記録（レコード）の暗号はここでする。
 *   鍵の交換: ECDHE の P-256・P-384（Android の BouncyCastle の計算）
 *   暗号: AES-128/256-GCM（BouncyCastle）・ChaCha20-Poly1305（dexvm.sys.crypto.ChaCha）
 *   署名の確かめ: ECDSA・RSA PKCS#1・RSA-PSS
 *   相手の証明書の確かめ: iPad に頼む（Sys.tlsVerify。Apple の信頼の設定と、名前の照合。取り消しの確かめで外へは行かない）
 * 無いもの: 前の接続の続き（セッションの再開・0-RTT）、お客さん側の証明書（頼まれたら「無し」と答える）、サーバー側。
 */
final class TlsClient {
    static final int CT_CCS = 20, CT_ALERT = 21, CT_HS = 22, CT_APP = 23;
    static final int MAX_PLAIN = 16384;

    // 暗号の組の番号と名前（並びは、こちらが好む順）
    static final int[] IDS13 = { 0x1301, 0x1302, 0x1303 };
    static final String[] NAMES13 = { "TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_CHACHA20_POLY1305_SHA256" };
    static final int[] IDS12 = { 0xc02b, 0xc02f, 0xc02c, 0xc030, 0xcca9, 0xcca8 };
    static final String[] NAMES12 = { "TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256", "TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256",
        "TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384", "TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384",
        "TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256", "TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305_SHA256" };
    static final String[] SUPPORTED_SUITES;
    static {
        SUPPORTED_SUITES = new String[NAMES13.length + NAMES12.length];
        System.arraycopy(NAMES13, 0, SUPPORTED_SUITES, 0, NAMES13.length);
        System.arraycopy(NAMES12, 0, SUPPORTED_SUITES, NAMES13.length, NAMES12.length);
    }
    static String suiteName(int id) {
        for (int i = 0; i < IDS13.length; i++) if (IDS13[i] == id) return NAMES13[i];
        for (int i = 0; i < IDS12.length; i++) if (IDS12[i] == id) return NAMES12[i];
        return null;
    }
    static int suiteId(String n) {
        for (int i = 0; i < NAMES13.length; i++) if (NAMES13[i].equals(n)) return IDS13[i];
        for (int i = 0; i < NAMES12.length; i++) if (NAMES12[i].equals(n)) return IDS12[i];
        return -1;
    }
    // 署名の形（TLS の番号）
    static final int[] SIG_SCHEMES = { 0x0403, 0x0804, 0x0401, 0x0503, 0x0805, 0x0501, 0x0603, 0x0806, 0x0601 };
    static final int GROUP_P256 = 0x0017, GROUP_P384 = 0x0018;
    private static final byte[] HRR_RANDOM = hex("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c");
    private static final byte[] DOWNGRADE12 = { 0x44, 0x4f, 0x57, 0x4e, 0x47, 0x52, 0x44, 0x01 };
    private static final SecureRandom RND = new SecureRandom();

    // ---- 設定（TlsEngine から） ----
    final String host;          // 名前の照合と SNI に使う（null なら証明書の鎖だけを確かめる）
    final int port;
    final boolean allow13, allow12;
    final int[] offer13, offer12;
    final String[] alpn;
    final javax.net.ssl.X509TrustManager appTrust;   // アプリが渡した確かめ役（iPad の確かめのあとに足して呼ぶ）
    final javax.net.ssl.SSLEngine owner;

    // ---- 状態 ----
    private static final int ST_START = 0, ST_SH = 1, ST_EE = 2, ST_CERT_CR = 3, ST_CERT = 4, ST_CV = 5, ST_FIN = 6,
        ST_CERT12 = 10, ST_SKE = 11, ST_SHD = 12, ST_CCS12 = 13, ST_FIN12 = 14, ST_DONE = 20, ST_FAIL = 30;
    private int st = ST_START;
    final ArrayDeque<byte[]> out = new ArrayDeque<>();   // 送る記録（でき上がった物）
    private final ByteArrayOutputStream hsIn = new ByteArrayOutputStream();   // 握手の途中の受け取り
    private final ByteArrayOutputStream transcript = new ByteArrayOutputStream();
    private byte[] clientRandom = new byte[32], serverRandom, sessionId = new byte[32];
    private byte[] firstHello;   // HelloRetryRequest のとき、1 回目の ClientHello
    private int group = GROUP_P256;
    private BigInteger ecPriv;
    private X9ECParameters ecParams;
    private boolean tls13, hrrDone, ems, certRequested;
    private byte[] certRequestContext = new byte[0];
    int suite = -1;
    private String hashAlg = "SHA-256";
    private int hashLen = 32;
    private byte[] hsSecret, masterSecret, cHsSecret, sHsSecret, cApSecret, sApSecret;
    private Rec readRec, writeRec;
    private byte[][] peerChain;            // 相手が送った鎖（DER）
    byte[][] verifiedChain;                // iPad が確かめた鎖
    private PublicKey peerKey;
    String selectedAlpn;
    boolean inboundClosed, outboundClosed, closeSent;

    TlsClient(javax.net.ssl.SSLEngine owner, String host, int port, String[] protocols, String[] suites, String[] alpn, javax.net.ssl.X509TrustManager appTrust) {
        this.owner = owner; this.host = host; this.port = port; this.alpn = alpn; this.appTrust = appTrust;
        boolean a13 = false, a12 = false;
        for (String p : protocols) { if ("TLSv1.3".equals(p)) a13 = true; if ("TLSv1.2".equals(p)) a12 = true; }
        java.util.ArrayList<Integer> o13 = new java.util.ArrayList<>(), o12 = new java.util.ArrayList<>();
        for (String s : suites) {
            int id = suiteId(s);
            if (id < 0) continue;
            if ((id & 0xff00) == 0x1300) o13.add(id); else o12.add(id);
        }
        if (o13.isEmpty()) a13 = false;
        if (o12.isEmpty()) a12 = false;
        allow13 = a13; allow12 = a12;
        offer13 = new int[o13.size()]; for (int i = 0; i < offer13.length; i++) offer13[i] = o13.get(i);
        offer12 = new int[o12.size()]; for (int i = 0; i < offer12.length; i++) offer12[i] = o12.get(i);
    }

    boolean handshaking() { return st != ST_DONE && st != ST_FAIL; }
    boolean done() { return st == ST_DONE; }
    boolean waitingForPeer() { return st != ST_START && handshaking(); }
    String protocol() { return st == ST_DONE ? (tls13 ? "TLSv1.3" : "TLSv1.2") : "NONE"; }

    // ======== 始め: ClientHello ========
    void start() throws SSLException {
        if (st != ST_START) return;
        if (!allow13 && !allow12) throw new SSLHandshakeException("No appropriate protocol (protocol is disabled or cipher suites are inappropriate)");
        RND.nextBytes(clientRandom);
        RND.nextBytes(sessionId);
        newKey(GROUP_P256);
        byte[] ch = clientHello(null);
        firstHello = ch;
        sendHs(ch);
        st = ST_SH;
    }

    private void newKey(int g) {
        group = g;
        ecParams = CustomNamedCurves.getByName(g == GROUP_P384 ? "secp384r1" : "secp256r1");
        BigInteger n = ecParams.getN();
        BigInteger d;
        do { d = new BigInteger(n.bitLength(), RND); } while (d.signum() == 0 || d.compareTo(n) >= 0);
        ecPriv = d;
    }
    private byte[] ecPub() { return ecParams.getG().multiply(ecPriv).normalize().getEncoded(false); }
    private byte[] ecShared(byte[] peer) throws SSLException {
        try {
            com.android.org.bouncycastle.math.ec.ECPoint q = ecParams.getCurve().decodePoint(peer);
            if (q.isInfinity() || !q.isValid()) throw new IllegalArgumentException("bad point");
            com.android.org.bouncycastle.math.ec.ECPoint s = q.multiply(ecPriv).normalize();
            if (s.isInfinity()) throw new IllegalArgumentException("infinity");
            return s.getAffineXCoord().getEncoded();
        } catch (RuntimeException e) { throw alert(47, "相手の鍵が正しくありません: " + e.getMessage()); }
    }

    private static boolean isIp(String h) {
        if (h == null || h.isEmpty()) return true;
        if (h.indexOf(':') >= 0) return true;
        for (int i = 0; i < h.length(); i++) { char c = h.charAt(i); if (c != '.' && (c < '0' || c > '9')) return false; }
        return true;
    }

    private byte[] clientHello(byte[] cookie) {
        W b = new W();
        b.u16(0x0303); b.raw(clientRandom); b.v8(sessionId);
        W cs = new W();
        if (allow13) for (int id : offer13) cs.u16(id);
        if (allow12) for (int id : offer12) cs.u16(id);
        cs.u16(0x00ff);   // TLS_EMPTY_RENEGOTIATION_INFO_SCSV
        b.v16(cs.bytes());
        b.u8(1); b.u8(0);   // 圧縮なし
        W ex = new W();
        if (!isIp(host)) {
            byte[] hn = host.getBytes(java.nio.charset.StandardCharsets.US_ASCII);
            W sn = new W(); sn.u8(0); sn.v16(hn);
            W l = new W(); l.v16(sn.bytes());
            ext(ex, 0, l.bytes());
        }
        W gr = new W(); gr.u16(GROUP_P256); gr.u16(GROUP_P384);
        W grl = new W(); grl.v16(gr.bytes()); ext(ex, 10, grl.bytes());
        ext(ex, 11, new byte[] { 1, 0 });
        W sa = new W(); for (int s : SIG_SCHEMES) sa.u16(s);
        W sal = new W(); sal.v16(sa.bytes()); ext(ex, 13, sal.bytes());
        if (alpn != null && alpn.length > 0) {
            W ap = new W();
            for (String p : alpn) { byte[] pb = p.getBytes(java.nio.charset.StandardCharsets.UTF_8); if (pb.length > 0 && pb.length < 256) ap.v8(pb); }
            W apl = new W(); apl.v16(ap.bytes()); ext(ex, 16, apl.bytes());
        }
        if (allow12) ext(ex, 23, new byte[0]);   // extended_master_secret
        if (allow13) {
            W sv = new W(); W svl = new W();
            sv.u16(0x0304); if (allow12) sv.u16(0x0303);
            svl.v8(sv.bytes()); ext(ex, 43, svl.bytes());
            if (cookie != null) ext(ex, 44, cookie);
            W ks = new W(); ks.u16(group); ks.v16(ecPub());
            W ksl = new W(); ksl.v16(ks.bytes()); ext(ex, 51, ksl.bytes());
        }
        b.v16(ex.bytes());
        return hsMsg(1, b.bytes());
    }
    private static void ext(W w, int type, byte[] body) { w.u16(type); w.v16(body); }
    private static byte[] hsMsg(int type, byte[] body) {
        W w = new W(); w.u8(type); w.u24(body.length); w.raw(body); return w.bytes();
    }

    // ======== 送る ========
    private void sendHs(byte[] msg) throws SSLException {
        transcript.write(msg, 0, msg.length);
        sendRecord(CT_HS, msg, 0, msg.length);
    }
    void sendRecord(int type, byte[] data, int off, int len) throws SSLException {
        // 握手の物は 16KB ずつに分ける（証明書が大きいことはないが念のため）
        if (len == 0 && type == CT_APP) return;
        do {
            int n = Math.min(MAX_PLAIN, len);
            out.add(writeRec == null ? plainRecord(type, data, off, n) : writeRec.seal(type, data, off, n));
            off += n; len -= n;
        } while (len > 0);
    }
    private static byte[] plainRecord(int type, byte[] d, int off, int len) {
        byte[] r = new byte[5 + len];
        r[0] = (byte) type; r[1] = 3; r[2] = 3; r[3] = (byte) (len >> 8); r[4] = (byte) len;
        System.arraycopy(d, off, r, 5, len);
        return r;
    }
    /** 1 つの記録にしたときの、平文の外に足される大きさ */
    int overhead() { return writeRec == null ? 5 : writeRec.overhead(); }

    void sendAlert(int level, int desc) {
        try { sendRecord(CT_ALERT, new byte[] { (byte) level, (byte) desc }, 0, 2); } catch (SSLException e) {}
    }
    void closeOutbound() {
        if (closeSent) return;
        closeSent = true; outboundClosed = true;
        if (st == ST_START) return;   // まだ何も送っていない
        sendAlert(1, 0);   // close_notify
    }
    private SSLException alert(int desc, String msg) {
        if (st != ST_FAIL) { st = ST_FAIL; out.clear(); sendAlert(2, desc); closeSent = true; outboundClosed = true; }
        return desc == 40 || desc == 42 || desc == 43 || desc == 46 || desc == 48 || desc == 51 ? new SSLHandshakeException(msg) : new SSLProtocolException(msg);
    }

    // ======== 受け取る: 1 つの記録 ========
    /** 記録の頭（5 バイト）から、記録全体の長さ。足りなければ -1 */
    static int recordLength(byte[] b, int off, int avail) {
        if (avail < 5) return -1;
        return 5 + ((b[off + 3] & 0xff) << 8 | (b[off + 4] & 0xff));
    }
    /** 受け取った記録の中で、アプリのデータになる分の最大 */
    int maxPlain(int recLen) { return readRec == null ? recLen - 5 : recLen - readRec.overheadIn(); }

    /** 1 つの記録を読む。アプリのデータならその平文、そうでなければ null */
    byte[] readRecord(byte[] r) throws SSLException {
        int type = r[0] & 0xff, len = r.length - 5;
        if ((r[1] & 0xff) != 3) throw alert(70, "TLS の記録の版が正しくありません");
        if (len > MAX_PLAIN + 2048) throw alert(22, "TLS の記録が大きすぎます");
        if (type == CT_CCS) {
            // TLS 1.3 の中継機器向けのダミー、または TLS 1.2 の「ここから暗号」
            if (len != 1 || r[5] != 1) throw alert(10, "change_cipher_spec が正しくありません");
            if (st == ST_CCS12) { readRec = pendingRead12; pendingRead12 = null; st = ST_FIN12; return null; }
            if (tls13 && handshaking()) return null;
            throw alert(10, "思っていない change_cipher_spec");
        }
        byte[] body; int ctype;
        if (readRec != null) {
            if (type != CT_APP && tls13) throw alert(10, "暗号のあとの記録の種類が正しくありません: " + type);
            byte[][] o = readRec.open(r);
            if (o == null) throw alert(20, "受け取った記録の暗号が合いません（bad_record_mac）");
            body = o[0]; ctype = o[1][0] & 0xff;
        } else {
            body = java.util.Arrays.copyOfRange(r, 5, r.length); ctype = type;
        }
        switch (ctype) {
            case CT_ALERT:
                if (body.length != 2) throw alert(50, "alert の長さが正しくありません");
                if (body[1] == 0) { inboundClosed = true; return null; }   // close_notify
                if (body[0] == 1 && body[1] == 90) return null;   // user_canceled（警告）
                st = ST_FAIL; inboundClosed = true;
                throw new SSLException("相手が TLS を止めました（alert " + (body[1] & 0xff) + " " + alertName(body[1] & 0xff) + "）");
            case CT_HS:
                if (body.length == 0) throw alert(10, "空の握手の記録");
                hsIn.write(body, 0, body.length);
                handleHs();
                return null;
            case CT_APP:
                if (st != ST_DONE) throw alert(10, "握手の前のアプリのデータ");
                if (inboundClosed) return null;
                return body;
            default:
                throw alert(10, "知らない記録の種類: " + ctype);
        }
    }

    private void handleHs() throws SSLException {
        while (true) {
            byte[] all = hsIn.toByteArray();
            if (all.length < 4) return;
            int n = (all[1] & 0xff) << 16 | (all[2] & 0xff) << 8 | (all[3] & 0xff);
            if (n > 65536 * 4) throw alert(50, "握手の物が大きすぎます");
            if (all.length < 4 + n) return;
            byte[] msg = java.util.Arrays.copyOf(all, 4 + n);
            hsIn.reset(); hsIn.write(all, 4 + n, all.length - 4 - n);
            onMessage(all[0] & 0xff, msg);
        }
    }

    private void onMessage(int type, byte[] msg) throws SSLException {
        R b = new R(msg, 4, msg.length);
        if (st == ST_DONE) { postHandshake(type, b); return; }
        switch (st) {
            case ST_SH:
                if (type != 2) throw alert(10, "ServerHello を待っています（来たのは " + type + "）");
                serverHello(msg, b); return;
            case ST_EE:
                if (type != 8) throw alert(10, "EncryptedExtensions を待っています");
                transcript.write(msg, 0, msg.length);
                readExtensions13(b.v16());
                st = ST_CERT_CR; return;
            case ST_CERT_CR:
                if (type == 13) {
                    transcript.write(msg, 0, msg.length);
                    certRequested = true; certRequestContext = b.v8();
                    st = ST_CERT; return;
                }
                // fall through
            case ST_CERT:
                if (type != 11) throw alert(10, "Certificate を待っています");
                transcript.write(msg, 0, msg.length);
                certificate(b, true);
                st = ST_CV; return;
            case ST_CV: {
                if (type != 15) throw alert(10, "CertificateVerify を待っています");
                byte[] th = hashNow();
                int scheme = b.u16(); byte[] sig = b.v16();
                W m = new W();
                for (int i = 0; i < 64; i++) m.u8(0x20);
                m.raw("TLS 1.3, server CertificateVerify".getBytes(java.nio.charset.StandardCharsets.US_ASCII)); m.u8(0); m.raw(th);
                if (scheme == 0x0401 || scheme == 0x0501 || scheme == 0x0601) throw alert(47, "TLS 1.3 では使えない署名の形");
                verifySig(scheme, m.bytes(), sig);
                transcript.write(msg, 0, msg.length);
                st = ST_FIN; return;
            }
            case ST_FIN: {
                if (type != 20) throw alert(10, "Finished を待っています");
                byte[] expect = hmac(expandLabel(sHsSecret, "finished", new byte[0], hashLen), hashNow());
                if (!MessageDigest.isEqual(expect, b.rest())) throw alert(51, "相手の Finished が合いません");
                transcript.write(msg, 0, msg.length);
                finish13(); return;
            }
            case ST_CERT12:
                if (type != 11) throw alert(10, "Certificate を待っています（TLS 1.2）");
                transcript.write(msg, 0, msg.length);
                certificate(b, false);
                st = ST_SKE; return;
            case ST_SKE: {
                if (type != 12) throw alert(10, "ServerKeyExchange を待っています（ECDHE）");
                transcript.write(msg, 0, msg.length);
                int start = b.pos;
                if (b.u8() != 3) throw alert(40, "名前つきの曲線ではありません");
                int g = b.u16();
                if (g != GROUP_P256 && g != GROUP_P384) throw alert(40, "知らない曲線: " + g);
                byte[] point = b.v8();
                byte[] params = java.util.Arrays.copyOfRange(msg, start, b.pos);
                int scheme = b.u16(); byte[] sig = b.v16();
                W signed = new W(); signed.raw(clientRandom); signed.raw(serverRandom); signed.raw(params);
                verifySig(scheme, signed.bytes(), sig);
                newKey(g);
                skePoint = point;
                st = ST_SHD; return;
            }
            case ST_SHD:
                if (type == 13) { transcript.write(msg, 0, msg.length); certRequested = true; return; }
                if (type != 14) throw alert(10, "ServerHelloDone を待っています");
                transcript.write(msg, 0, msg.length);
                clientFlight12(); return;
            case ST_FIN12: {
                if (type != 20) throw alert(10, "Finished を待っています（TLS 1.2）");
                byte[] expect = prf(masterSecret, "server finished", hashNow(), 12);
                if (!MessageDigest.isEqual(expect, b.rest())) throw alert(51, "相手の Finished が合いません");
                transcript.write(msg, 0, msg.length);
                st = ST_DONE; return;
            }
            default:
                throw alert(10, "思っていない握手の物: " + type);
        }
    }
    private byte[] skePoint;
    private Rec pendingRead12;

    private void serverHello(byte[] msg, R b) throws SSLException {
        int ver = b.u16();
        byte[] rnd = b.raw(32);
        byte[] sid = b.v8();
        int cs = b.u16();
        int comp = b.u8();
        byte[] exts = b.left() > 0 ? b.v16() : new byte[0];
        if (comp != 0) throw alert(47, "圧縮は使えません");
        boolean hrr = java.util.Arrays.equals(rnd, HRR_RANDOM);
        // 拡張を読む
        int sv = -1, ksGroup = -1; byte[] ksKey = null, cookie = null; boolean emsSeen = false, reneg = false; String ap = null;
        R e = new R(exts, 0, exts.length);
        java.util.HashSet<Integer> seen = new java.util.HashSet<>();
        while (e.left() > 0) {
            int t = e.u16(); byte[] d = e.v16();
            if (!seen.add(t)) throw alert(47, "同じ拡張が 2 つ: " + t);
            R x = new R(d, 0, d.length);
            switch (t) {
                case 43: sv = x.u16(); break;
                case 51: ksGroup = x.u16(); if (!hrr) ksKey = x.v16(); break;
                case 44: cookie = d; break;
                case 23: emsSeen = true; break;
                case 0xff01: reneg = true; if (d.length != 1 || d[0] != 0) throw alert(40, "renegotiation_info が正しくありません"); break;
                case 16: { R l = new R(d, 2, d.length); ap = new String(l.v8(), java.nio.charset.StandardCharsets.UTF_8); break; }
                default: break;
            }
        }
        if (sv == 0x0304) {
            if (!allow13) throw alert(70, "TLS 1.3 は使わない設定です");
            if (!java.util.Arrays.equals(sid, sessionId)) throw alert(47, "session id が合いません");
            tls13 = true;
            String name = suiteName(cs);
            if (name == null || (cs & 0xff00) != 0x1300 || !contains(offer13, cs)) throw alert(47, "頼んでいない暗号の組: " + Integer.toHexString(cs));
            if (suite >= 0 && suite != cs) throw alert(47, "暗号の組が変わりました");
            suite = cs; setHash(cs == 0x1302 ? "SHA-384" : "SHA-256");
            if (hrr) {
                if (hrrDone) throw alert(10, "HelloRetryRequest が 2 回来ました");
                hrrDone = true;
                if (ksGroup != GROUP_P256 && ksGroup != GROUP_P384) throw alert(47, "知らない曲線を頼まれました: " + ksGroup);
                if (ksGroup == group && cookie == null) throw alert(47, "HelloRetryRequest に変える所がありません");
                // 1 回目の ClientHello は、その要約に置きかえる（RFC 8446 4.4.1）
                byte[] h1 = digest(firstHello);
                transcript.reset();
                byte[] mh = new byte[4 + h1.length]; mh[0] = (byte) 254; mh[3] = (byte) h1.length; System.arraycopy(h1, 0, mh, 4, h1.length);
                transcript.write(mh, 0, mh.length);
                transcript.write(msg, 0, msg.length);
                if (ksGroup != group) newKey(ksGroup);
                sendHs(clientHello(cookie));
                return;
            }
            transcript.write(msg, 0, msg.length);
            serverRandom = rnd;
            if (ksGroup != group || ksKey == null) throw alert(47, "鍵の交換の相手の鍵がありません");
            byte[] shared = ecShared(ksKey);
            // 鍵を作る（RFC 8446 7.1）
            byte[] zeros = new byte[hashLen];
            byte[] early = hkdfExtract(zeros, zeros);
            byte[] derived = expandLabel(early, "derived", digest(new byte[0]), hashLen);
            hsSecret = hkdfExtract(derived, shared);
            byte[] th = hashNow();
            cHsSecret = expandLabel(hsSecret, "c hs traffic", th, hashLen);
            sHsSecret = expandLabel(hsSecret, "s hs traffic", th, hashLen);
            readRec = Rec.tls13(cs, this, sHsSecret);
            st = ST_EE;
            return;
        }
        // ---- TLS 1.2 ----
        if (hrr) throw alert(47, "TLS 1.2 の HelloRetryRequest");
        if (ver != 0x0303 || !allow12) throw alert(70, ver < 0x0303 ? "相手は TLS 1.1 以下しか使えません（DexVM は 1.2 以上）" : "TLS 1.2 は使わない設定です");
        if (allow13) {
            byte[] tail = java.util.Arrays.copyOfRange(rnd, 24, 32);
            if (java.util.Arrays.equals(tail, DOWNGRADE12)) throw alert(47, "TLS 1.3 から下げられています（攻撃のおそれ）");
        }
        String name = suiteName(cs);
        if (name == null || (cs & 0xff00) == 0x1300 || !contains(offer12, cs)) throw alert(47, "頼んでいない暗号の組: " + Integer.toHexString(cs));
        suite = cs; setHash(cs == 0xc02c || cs == 0xc030 ? "SHA-384" : "SHA-256");
        ems = emsSeen;
        if (ap != null) {
            boolean ok = false;
            if (alpn != null) for (String p : alpn) if (p.equals(ap)) ok = true;
            if (!ok) throw alert(110, "頼んでいない ALPN: " + ap);
            selectedAlpn = ap;
        }
        serverRandom = rnd;
        transcript.write(msg, 0, msg.length);
        st = ST_CERT12;
    }
    private static boolean contains(int[] a, int v) { for (int x : a) if (x == v) return true; return false; }

    private void readExtensions13(byte[] exts) throws SSLException {
        R e = new R(exts, 0, exts.length);
        while (e.left() > 0) {
            int t = e.u16(); byte[] d = e.v16();
            if (t == 16) {
                R l = new R(d, 2, d.length);
                selectedAlpn = new String(l.v8(), java.nio.charset.StandardCharsets.UTF_8);
                boolean ok = false;
                if (alpn != null) for (String p : alpn) if (p.equals(selectedAlpn)) ok = true;
                if (!ok) throw alert(110, "頼んでいない ALPN: " + selectedAlpn);
            }
        }
    }

    // ---- 証明書 ----
    private void certificate(R b, boolean is13) throws SSLException {
        if (is13) b.v8();   // request context
        byte[] list = b.v24();
        R l = new R(list, 0, list.length);
        java.util.ArrayList<byte[]> chain = new java.util.ArrayList<>();
        while (l.left() > 0) {
            chain.add(l.v24());
            if (is13) l.v16();   // 証明書ごとの拡張
        }
        if (chain.isEmpty()) throw alert(42, "相手が証明書を送ってきません");
        if (chain.size() > 16) throw alert(42, "証明書の鎖が長すぎます");
        peerChain = chain.toArray(new byte[0][]);
        // 1) iPad に確かめてもらう（信頼の設定・期限・名前の照合）
        try {
            verifiedChain = dexvm.sys.Sys.tlsVerify(isIp(host) ? null : host, peerChain);
        } catch (java.io.IOException ex) {
            throw alert(42, "証明書の確認に失敗しました（" + (host == null ? "名前なし" : host) + "）: " + ex.getMessage());
        }
        X509Certificate[] certs;
        try {
            java.security.cert.CertificateFactory cf = java.security.cert.CertificateFactory.getInstance("X.509");
            certs = new X509Certificate[peerChain.length];
            for (int i = 0; i < certs.length; i++) certs[i] = (X509Certificate) cf.generateCertificate(new java.io.ByteArrayInputStream(peerChain[i]));
            peerKey = certs[0].getPublicKey();
        } catch (Exception ex) { throw alert(42, "証明書が読めません: " + ex); }
        if (peerKey == null) throw alert(43, "証明書の鍵の形が使えません");
        // 2) アプリが自分の確かめ役を渡していたら、それも呼ぶ（証明書の固定など）。iPad の確かめは省かない
        if (appTrust != null && !(appTrust instanceof TrustManagerFactoryImpl.DeviceTrust)) {
            String auth = peerKey instanceof RSAPublicKey ? (is13 ? "GENERIC" : "ECDHE_RSA") : (is13 ? "GENERIC" : "ECDHE_ECDSA");
            try {
                if (appTrust instanceof javax.net.ssl.X509ExtendedTrustManager)
                    ((javax.net.ssl.X509ExtendedTrustManager) appTrust).checkServerTrusted(certs, auth, owner);
                else appTrust.checkServerTrusted(certs, auth);
            } catch (java.security.cert.CertificateException ex) {
                throw alert(42, "アプリの確かめ役が証明書を断りました: " + ex.getMessage());
            } catch (LinkageError | UnsupportedOperationException ex) {
                // DexVM にまだ無い部品で確かめ役が動けない。iPad の確かめは済んでいるので続ける（ログに残す）
                dexvm.sys.Sys.log("SSLEngine: アプリの確かめ役が動けません（iPad の確かめで続けます）: " + ex);
            }
        }
    }

    private void verifySig(int scheme, byte[] data, byte[] sig) throws SSLException {
        boolean ok;
        try {
            int h = scheme >> 8, s = scheme & 0xff;
            if (scheme == 0x0804 || scheme == 0x0805 || scheme == 0x0806) {
                if (!(peerKey instanceof RSAPublicKey)) throw alert(47, "鍵と署名の形が合いません");
                String alg = scheme == 0x0804 ? "SHA-256" : scheme == 0x0805 ? "SHA-384" : "SHA-512";
                ok = pssVerify((RSAPublicKey) peerKey, alg, data, sig);
            } else if (s == 3 || s == 1) {
                String hn = h == 4 ? "SHA256" : h == 5 ? "SHA384" : h == 6 ? "SHA512" : null;
                if (hn == null) throw alert(47, "使えない署名の形: " + Integer.toHexString(scheme));
                if (s == 3 && peerKey instanceof RSAPublicKey) throw alert(47, "鍵と署名の形が合いません");
                if (s == 1 && !(peerKey instanceof RSAPublicKey)) throw alert(47, "鍵と署名の形が合いません");
                java.security.Signature v = java.security.Signature.getInstance(hn + (s == 3 ? "withECDSA" : "withRSA"));
                v.initVerify(peerKey); v.update(data);
                ok = v.verify(sig);
            } else throw alert(47, "使えない署名の形: " + Integer.toHexString(scheme));
        } catch (SSLException e) { throw e; }
        catch (Exception e) { ok = false; }
        if (!ok) throw alert(51, "相手の署名が合いません");
    }

    static boolean pssVerify(RSAPublicKey k, String alg, byte[] msg, byte[] sig) throws Exception {
        BigInteger n = k.getModulus(), s = new BigInteger(1, sig);
        if (s.compareTo(n) >= 0) return false;
        BigInteger m = s.modPow(k.getPublicExponent(), n);
        int emBits = n.bitLength() - 1, emLen = (emBits + 7) / 8;
        MessageDigest md = MessageDigest.getInstance(alg);
        int hLen = md.getDigestLength(), sLen = hLen;
        byte[] mb = m.toByteArray();
        int skip = 0; while (skip < mb.length - 1 && mb[skip] == 0) skip++;
        if (mb.length - skip > emLen) return false;
        byte[] em = new byte[emLen];
        System.arraycopy(mb, skip, em, emLen - (mb.length - skip), mb.length - skip);
        byte[] mHash = md.digest(msg);
        if (emLen < hLen + sLen + 2 || (em[emLen - 1] & 0xff) != 0xbc) return false;
        int dbLen = emLen - hLen - 1;
        byte[] hh = java.util.Arrays.copyOfRange(em, dbLen, dbLen + hLen);
        int top = 8 * emLen - emBits;
        if (top > 0 && (em[0] & (0xff << (8 - top)) & 0xff) != 0) return false;
        byte[] mask = mgf1(md, hh, dbLen);
        byte[] db = new byte[dbLen];
        for (int i = 0; i < dbLen; i++) db[i] = (byte) (em[i] ^ mask[i]);
        if (top > 0) db[0] &= (byte) (0xff >>> top);
        int ps = emLen - hLen - sLen - 2;
        for (int i = 0; i < ps; i++) if (db[i] != 0) return false;
        if (db[ps] != 1) return false;
        md.reset(); md.update(new byte[8]); md.update(mHash); md.update(db, dbLen - sLen, sLen);
        return MessageDigest.isEqual(md.digest(), hh);
    }
    private static byte[] mgf1(MessageDigest md, byte[] seed, int len) {
        byte[] out = new byte[len];
        int done = 0;
        for (int c = 0; done < len; c++) {
            md.reset(); md.update(seed); md.update(new byte[] { (byte) (c >>> 24), (byte) (c >>> 16), (byte) (c >>> 8), (byte) c });
            byte[] h = md.digest();
            int n = Math.min(h.length, len - done);
            System.arraycopy(h, 0, out, done, n); done += n;
        }
        return out;
    }

    // ---- TLS 1.3 の終わり ----
    private void finish13() throws SSLException {
        byte[] thSf = hashNow();
        byte[] derived = expandLabel(hsSecret, "derived", digest(new byte[0]), hashLen);
        masterSecret = hkdfExtract(derived, new byte[hashLen]);
        cApSecret = expandLabel(masterSecret, "c ap traffic", thSf, hashLen);
        sApSecret = expandLabel(masterSecret, "s ap traffic", thSf, hashLen);
        // 中継機器向けのダミー（相手の ServerHello のあと、こちらの 2 回目の前）
        out.add(new byte[] { CT_CCS, 3, 3, 0, 1, 1 });
        writeRec = Rec.tls13(suite, this, cHsSecret);
        if (certRequested) {
            W c = new W(); c.v8(certRequestContext); c.u24(0);
            sendHs(hsMsg(11, c.bytes()));
        }
        byte[] fin = hmac(expandLabel(cHsSecret, "finished", new byte[0], hashLen), hashNow());
        sendHs(hsMsg(20, fin));
        writeRec = Rec.tls13(suite, this, cApSecret);
        readRec = Rec.tls13(suite, this, sApSecret);
        st = ST_DONE;
    }

    private void postHandshake(int type, R b) throws SSLException {
        if (!tls13) {
            if (type == 0) return;   // HelloRequest: 握手のやり直しはしない（断りの警告は送らずに無視する。本物の多くも同じ）
            throw alert(10, "握手のあとの思っていない物: " + type);
        }
        if (type == 4) return;   // NewSessionTicket: 再開は使わないので捨てる
        if (type == 24) {        // KeyUpdate
            int req = b.u8();
            sApSecret = expandLabel(sApSecret, "traffic upd", new byte[0], hashLen);
            readRec = Rec.tls13(suite, this, sApSecret);
            if (req == 1 && !closeSent) {
                byte[] m = hsMsg(24, new byte[] { 0 });
                sendRecord(CT_HS, m, 0, m.length);
                cApSecret = expandLabel(cApSecret, "traffic upd", new byte[0], hashLen);
                writeRec = Rec.tls13(suite, this, cApSecret);
            }
            return;
        }
        if (type == 13) throw alert(10, "握手のあとの証明書の頼みには答えられません");
        throw alert(10, "握手のあとの思っていない物: " + type);
    }

    // ---- TLS 1.2 のこちらの番 ----
    private void clientFlight12() throws SSLException {
        if (certRequested) sendHs(hsMsg(11, new byte[] { 0, 0, 0 }));
        byte[] pub = ecPub();
        byte[] shared = ecShared(skePoint);
        W ck = new W(); ck.v8(pub);
        sendHs(hsMsg(16, ck.bytes()));
        if (ems) masterSecret = prf(shared, "extended master secret", hashNow(), 48);
        else masterSecret = prf(shared, "master secret", cat(clientRandom, serverRandom), 48);
        boolean chacha = suite == 0xcca8 || suite == 0xcca9;
        int keyLen = (suite == 0xc02c || suite == 0xc030 || chacha) ? 32 : 16, ivLen = chacha ? 12 : 4;
        byte[] kb = prf(masterSecret, "key expansion", cat(serverRandom, clientRandom), 2 * keyLen + 2 * ivLen);
        byte[] ck1 = java.util.Arrays.copyOfRange(kb, 0, keyLen), sk = java.util.Arrays.copyOfRange(kb, keyLen, 2 * keyLen);
        byte[] civ = java.util.Arrays.copyOfRange(kb, 2 * keyLen, 2 * keyLen + ivLen), siv = java.util.Arrays.copyOfRange(kb, 2 * keyLen + ivLen, 2 * keyLen + 2 * ivLen);
        out.add(new byte[] { CT_CCS, 3, 3, 0, 1, 1 });
        writeRec = Rec.tls12(chacha, ck1, civ);
        byte[] fin = prf(masterSecret, "client finished", hashNow(), 12);
        sendHs(hsMsg(20, fin));
        pendingRead12 = Rec.tls12(chacha, sk, siv);
        st = ST_CCS12;
    }

    // ======== 計算 ========
    private void setHash(String a) { hashAlg = a; hashLen = a.equals("SHA-384") ? 48 : 32; }
    private byte[] digest(byte[] d) {
        try { return MessageDigest.getInstance(hashAlg).digest(d); } catch (Exception e) { throw new IllegalStateException(e); }
    }
    private byte[] hashNow() { return digest(transcript.toByteArray()); }
    private String macName() { return hashAlg.equals("SHA-384") ? "HmacSHA384" : "HmacSHA256"; }
    byte[] hmac(byte[] key, byte[] data) {
        try {
            Mac m = Mac.getInstance(macName());
            // 長さ 0 の鍵は、0 を並べた鍵と同じ（HMAC は鍵を 0 で埋める）。SecretKeySpec は長さ 0 を受けないので
            m.init(new SecretKeySpec(key.length == 0 ? new byte[hashLen] : key, macName()));
            return m.doFinal(data);
        } catch (Exception e) { throw new IllegalStateException(e); }
    }
    private byte[] hkdfExtract(byte[] salt, byte[] ikm) { return hmac(salt, ikm); }
    byte[] hkdfExpand(byte[] prk, byte[] info, int len) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] t = new byte[0];
        for (int i = 1; o.size() < len; i++) {
            t = hmac(prk, cat(t, info, new byte[] { (byte) i }));
            o.write(t, 0, t.length);
        }
        return java.util.Arrays.copyOf(o.toByteArray(), len);
    }
    byte[] expandLabel(byte[] secret, String label, byte[] ctx, int len) {
        byte[] l = ("tls13 " + label).getBytes(java.nio.charset.StandardCharsets.US_ASCII);
        W w = new W(); w.u16(len); w.v8(l); w.v8(ctx);
        return hkdfExpand(secret, w.bytes(), len);
    }
    /** TLS 1.2 の PRF（P_SHA256 または P_SHA384） */
    private byte[] prf(byte[] secret, String label, byte[] seed, int len) {
        byte[] s = cat(label.getBytes(java.nio.charset.StandardCharsets.US_ASCII), seed);
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] a = s;
        while (o.size() < len) {
            a = hmac(secret, a);
            byte[] p = hmac(secret, cat(a, s));
            o.write(p, 0, p.length);
        }
        return java.util.Arrays.copyOf(o.toByteArray(), len);
    }
    static byte[] cat(byte[]... parts) {
        int n = 0; for (byte[] p : parts) n += p.length;
        byte[] r = new byte[n]; int i = 0;
        for (byte[] p : parts) { System.arraycopy(p, 0, r, i, p.length); i += p.length; }
        return r;
    }
    static byte[] hex(String s) {
        byte[] b = new byte[s.length() / 2];
        for (int i = 0; i < b.length; i++) b[i] = (byte) Integer.parseInt(s.substring(2 * i, 2 * i + 2), 16);
        return b;
    }
    static String alertName(int d) {
        switch (d) {
            case 10: return "unexpected_message"; case 20: return "bad_record_mac"; case 22: return "record_overflow";
            case 40: return "handshake_failure"; case 42: return "bad_certificate"; case 43: return "unsupported_certificate";
            case 44: return "certificate_revoked"; case 45: return "certificate_expired"; case 46: return "certificate_unknown";
            case 47: return "illegal_parameter"; case 48: return "unknown_ca"; case 50: return "decode_error"; case 51: return "decrypt_error";
            case 70: return "protocol_version"; case 71: return "insufficient_security"; case 80: return "internal_error";
            case 86: return "inappropriate_fallback"; case 90: return "user_canceled"; case 109: return "missing_extension";
            case 110: return "unsupported_extension"; case 112: return "unrecognized_name"; case 116: return "certificate_required";
            case 120: return "no_application_protocol"; default: return "?";
        }
    }

    // ======== 1 方向の記録の暗号 ========
    static final class Rec {
        final boolean v13, chacha;
        final byte[] key, iv;
        long seq;
        private GCMBlockCipher gcm;
        private Rec(boolean v13, boolean chacha, byte[] key, byte[] iv) { this.v13 = v13; this.chacha = chacha; this.key = key; this.iv = iv; }
        static Rec tls13(int suite, TlsClient c, byte[] secret) {
            int kl = suite == 0x1301 ? 16 : 32;
            return new Rec(true, suite == 0x1303, c.expandLabel(secret, "key", new byte[0], kl), c.expandLabel(secret, "iv", new byte[0], 12));
        }
        static Rec tls12(boolean chacha, byte[] key, byte[] iv) { return new Rec(false, chacha, key, iv); }
        int overhead() { return v13 ? 5 + 1 + 16 : chacha ? 5 + 16 : 5 + 8 + 16; }
        int overheadIn() { return v13 ? 5 + 16 : chacha ? 5 + 16 : 5 + 8 + 16; }
        private byte[] nonce(byte[] explicit) {
            byte[] n = new byte[12];
            if (!v13 && !chacha) { System.arraycopy(iv, 0, n, 0, 4); System.arraycopy(explicit, 0, n, 4, 8); return n; }
            System.arraycopy(iv, 0, n, 0, 12);
            for (int i = 0; i < 8; i++) n[4 + i] ^= (byte) (seq >>> (56 - 8 * i));
            return n;
        }
        private byte[] seqBytes() { byte[] s = new byte[8]; for (int i = 0; i < 8; i++) s[i] = (byte) (seq >>> (56 - 8 * i)); return s; }
        private byte[] aead(boolean enc, byte[] nonce, byte[] aad, byte[] d, int off, int len) {
            if (chacha) return enc ? dexvm.sys.crypto.ChaCha.seal(key, nonce, aad, d, off, len) : dexvm.sys.crypto.ChaCha.open(key, nonce, aad, d, off, len);
            if (gcm == null) gcm = new GCMBlockCipher(new AESEngine());
            gcm.init(enc, new AEADParameters(new KeyParameter(key), 128, nonce, aad));
            byte[] o = new byte[gcm.getOutputSize(len)];
            try {
                int n = gcm.processBytes(d, off, len, o, 0);
                n += gcm.doFinal(o, n);
                return n == o.length ? o : java.util.Arrays.copyOf(o, n);
            } catch (Exception e) { if (enc) throw new IllegalStateException(e); return null; }
        }
        byte[] seal(int type, byte[] d, int off, int len) {
            byte[] rec;
            if (v13) {
                byte[] inner = new byte[len + 1];
                System.arraycopy(d, off, inner, 0, len); inner[len] = (byte) type;
                int cl = inner.length + 16;
                byte[] hdr = { CT_APP, 3, 3, (byte) (cl >> 8), (byte) cl };
                byte[] ct = aead(true, nonce(null), hdr, inner, 0, inner.length);
                rec = cat(hdr, ct);
            } else {
                byte[] sq = seqBytes();
                byte[] aad = cat(sq, new byte[] { (byte) type, 3, 3, (byte) (len >> 8), (byte) len });
                byte[] ct = aead(true, nonce(sq), aad, d, off, len);
                int cl = ct.length + (chacha ? 0 : 8);
                byte[] hdr = { (byte) type, 3, 3, (byte) (cl >> 8), (byte) cl };
                rec = chacha ? cat(hdr, ct) : cat(hdr, sq, ct);
            }
            seq++;
            return rec;
        }
        /** 戻す: [平文, {本当の種類}]。合わなければ null */
        byte[][] open(byte[] r) {
            int len = r.length - 5;
            if (v13) {
                byte[] hdr = java.util.Arrays.copyOf(r, 5);
                byte[] p = aead(false, nonce(null), hdr, r, 5, len);
                if (p == null) return null;
                seq++;
                int i = p.length - 1;
                while (i >= 0 && p[i] == 0) i--;
                if (i < 0) return null;
                return new byte[][] { java.util.Arrays.copyOf(p, i), { p[i] } };
            }
            byte[] sq = seqBytes();
            int off = 5, n = len;
            byte[] explicit = null;
            if (!chacha) { if (len < 24) return null; explicit = java.util.Arrays.copyOfRange(r, 5, 13); off = 13; n = len - 8; }
            else if (len < 16) return null;
            int pl = n - 16;
            byte[] aad = cat(sq, new byte[] { r[0], 3, 3, (byte) (pl >> 8), (byte) pl });
            byte[] p = aead(false, nonce(explicit), aad, r, off, n);
            if (p == null) return null;
            seq++;
            return new byte[][] { p, { r[0] } };
        }
    }

    // ======== 書く・読む道具 ========
    static final class W {
        private final ByteArrayOutputStream o = new ByteArrayOutputStream();
        void u8(int v) { o.write(v); }
        void u16(int v) { o.write(v >> 8); o.write(v); }
        void u24(int v) { o.write(v >> 16); o.write(v >> 8); o.write(v); }
        void raw(byte[] b) { o.write(b, 0, b.length); }
        void v8(byte[] b) { u8(b.length); raw(b); }
        void v16(byte[] b) { u16(b.length); raw(b); }
        void v24(byte[] b) { u24(b.length); raw(b); }
        byte[] bytes() { return o.toByteArray(); }
    }
    final class R {
        final byte[] b; int pos; final int end;
        R(byte[] b, int pos, int end) { this.b = b; this.pos = pos; this.end = end; }
        int left() { return end - pos; }
        private void need(int n) throws SSLException { if (n < 0 || pos + n > end) throw alert(50, "TLS の物の長さが正しくありません"); }
        int u8() throws SSLException { need(1); return b[pos++] & 0xff; }
        int u16() throws SSLException { need(2); int v = (b[pos] & 0xff) << 8 | (b[pos + 1] & 0xff); pos += 2; return v; }
        int u24() throws SSLException { need(3); int v = (b[pos] & 0xff) << 16 | (b[pos + 1] & 0xff) << 8 | (b[pos + 2] & 0xff); pos += 3; return v; }
        byte[] raw(int n) throws SSLException { need(n); byte[] r = java.util.Arrays.copyOfRange(b, pos, pos + n); pos += n; return r; }
        byte[] v8() throws SSLException { return raw(u8()); }
        byte[] v16() throws SSLException { return raw(u16()); }
        byte[] v24() throws SSLException { return raw(u24()); }
        byte[] rest() { byte[] r = java.util.Arrays.copyOfRange(b, pos, end); pos = end; return r; }
    }
}
