package dexvm.sys;

import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.content.pm.SigningDetails;
import android.content.pm.SigningInfo;
import java.io.RandomAccessFile;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.HashMap;

/**
 * APK の署名の証明書を読む（v3 か v2 の署名ブロックから。検証はしない）。
 * アプリが自分やシステム（"android"）の署名を尋ねたときに答えるため。
 */
public final class Signing {
    private static final HashMap<String, Signature[]> cache = new HashMap<>();
    /** システムの APK（端末に無ければ、取っておいた証明書で答える） */
    public static final String SYSTEM = "/system/framework/framework-res.apk";

    /** 証明書（無い・読めない時は null） */
    public static synchronized Signature[] certs(String apk) {
        if (cache.containsKey(apk)) return cache.get(apk);
        Signature[] s = null;
        try { s = read(apk); } catch (Throwable t) {
            if (!apk.equals(SYSTEM)) Sys.log("署名が読めません: " + apk + " " + t);
        }
        if (s == null && apk.equals(SYSTEM)) s = new Signature[] { new Signature(PlatformCert.HEX) };
        cache.put(apk, s);
        return s;
    }

    /** flags が署名を求めていれば pi に入れる */
    public static void fill(PackageInfo pi, String apk, long flags) {
        if ((flags & (PackageManager.GET_SIGNATURES | PackageManager.GET_SIGNING_CERTIFICATES)) == 0) return;
        Signature[] s = certs(apk);
        if (s == null) return;
        if ((flags & PackageManager.GET_SIGNATURES) != 0) pi.signatures = s;
        if ((flags & PackageManager.GET_SIGNING_CERTIFICATES) != 0) {
            try {
                pi.signingInfo = new SigningInfo(new SigningDetails(s, SigningDetails.SignatureSchemeVersion.SIGNING_BLOCK_V3, new android.util.ArraySet<>(), null));
            } catch (Throwable t) { Sys.log("署名の情報が作れません: " + t); }
        }
    }

    private static Signature[] read(String apk) throws Exception {
        try (RandomAccessFile f = new RandomAccessFile(apk, "r")) {
            long len = f.length();
            int tail = (int) Math.min(len, 65536 + 22);
            byte[] t = new byte[tail];
            f.seek(len - tail); f.readFully(t);
            int eocd = -1;
            for (int i = tail - 22; i >= 0; i--) {
                if (t[i] == 0x50 && t[i + 1] == 0x4b && t[i + 2] == 0x05 && t[i + 3] == 0x06) { eocd = i; break; }
            }
            if (eocd < 0) return null;
            long cd = ByteBuffer.wrap(t, eocd + 16, 4).order(ByteOrder.LITTLE_ENDIAN).getInt() & 0xffffffffL;
            if (cd < 32) return null;
            byte[] foot = new byte[24];
            f.seek(cd - 24); f.readFully(foot);
            ByteBuffer fb = ByteBuffer.wrap(foot).order(ByteOrder.LITTLE_ENDIAN);
            long size = fb.getLong(0);
            if (!new String(foot, 8, 16, "US-ASCII").equals("APK Sig Block 42")) return null;
            if (size < 24 || size > cd) return null;
            byte[] blk = new byte[(int) (size - 24)];
            f.seek(cd - size); f.readFully(blk);
            ByteBuffer b = ByteBuffer.wrap(blk).order(ByteOrder.LITTLE_ENDIAN);
            byte[] v2 = null, v3 = null;
            while (b.remaining() >= 12) {
                long l = b.getLong();
                int id = b.getInt();
                int vl = (int) l - 4;
                if (vl < 0 || vl > b.remaining()) break;
                byte[] v = new byte[vl]; b.get(v);
                if (id == 0xf05368c0) v3 = v; else if (id == 0x7109871a) v2 = v;
            }
            byte[] v = v3 != null ? v3 : v2;
            if (v == null) return null;
            ByteBuffer s = ByteBuffer.wrap(v).order(ByteOrder.LITTLE_ENDIAN);
            ByteBuffer signers = sub(s);
            ByteBuffer signer = sub(signers);
            ByteBuffer signed = sub(signer);
            sub(signed);                       // 要約（digests）
            ByteBuffer certs = sub(signed);
            java.util.ArrayList<Signature> out = new java.util.ArrayList<>();
            while (certs.remaining() >= 4) {
                ByteBuffer c = sub(certs);
                byte[] der = new byte[c.remaining()]; c.get(der);
                out.add(new Signature(der));
            }
            return out.isEmpty() ? null : out.subList(0, 1).toArray(new Signature[0]);
        }
    }

    private static ByteBuffer sub(ByteBuffer b) {
        int n = b.getInt();
        if (n < 0 || n > b.remaining()) throw new IllegalArgumentException("署名ブロックが壊れています");
        ByteBuffer r = b.slice().order(ByteOrder.LITTLE_ENDIAN);
        r.limit(n);
        b.position(b.position() + n);
        return r;
    }
    /** 署名の証明書の中に cert があるか（type 0 = 証明書の中身そのもの、1 = その SHA-256） */
    public static boolean has(String apk, byte[] cert, int type) {
        Signature[] s = certs(apk);
        if (s == null || cert == null) return false;
        for (Signature g : s) {
            byte[] b = g.toByteArray();
            if (type == 1) {
                try { b = java.security.MessageDigest.getInstance("SHA-256").digest(b); } catch (Exception e) { return false; }
            }
            if (java.util.Arrays.equals(b, cert)) return true;
        }
        return false;
    }
}
