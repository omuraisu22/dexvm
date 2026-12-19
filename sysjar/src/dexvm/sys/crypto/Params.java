package dexvm.sys.crypto;

import java.security.AlgorithmParametersSpi;
import java.security.spec.AlgorithmParameterSpec;
import java.security.spec.InvalidParameterSpecException;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.IvParameterSpec;

/** AlgorithmParameters の「GCM」と「AES」（IV だけ）。DER で書き出す */
public class Params extends AlgorithmParametersSpi {
    private final boolean gcm;
    private byte[] iv;
    private int tag = 128;
    protected Params(boolean gcm) { this.gcm = gcm; }
    @Override protected void engineInit(AlgorithmParameterSpec s) throws InvalidParameterSpecException {
        if (s instanceof GCMParameterSpec) { iv = ((GCMParameterSpec) s).getIV(); tag = ((GCMParameterSpec) s).getTLen(); }
        else if (s instanceof IvParameterSpec) iv = ((IvParameterSpec) s).getIV();
        else throw new InvalidParameterSpecException("unsupported " + s);
    }
    @Override protected void engineInit(byte[] b) throws java.io.IOException {
        try {
            if (gcm) {   // SEQUENCE { OCTET STRING iv, INTEGER tagBytes }
                int ivl = b[3] & 0xff;
                iv = new byte[ivl]; System.arraycopy(b, 4, iv, 0, ivl);
                int i = 4 + ivl;
                tag = (i < b.length && b[i] == 2) ? (b[i + 2] & 0xff) * 8 : 96;
            } else {     // OCTET STRING iv
                iv = new byte[b[1] & 0xff]; System.arraycopy(b, 2, iv, 0, iv.length);
            }
        } catch (RuntimeException e) { throw new java.io.IOException("bad parameters"); }
    }
    @Override protected void engineInit(byte[] b, String format) throws java.io.IOException { engineInit(b); }
    @Override protected <T extends AlgorithmParameterSpec> T engineGetParameterSpec(Class<T> c) throws InvalidParameterSpecException {
        if (gcm && c.isAssignableFrom(GCMParameterSpec.class)) return c.cast(new GCMParameterSpec(tag, iv));
        if (c.isAssignableFrom(IvParameterSpec.class)) return c.cast(new IvParameterSpec(iv));
        throw new InvalidParameterSpecException("unsupported " + c);
    }
    @Override protected byte[] engineGetEncoded() {
        if (gcm) {
            byte[] o = new byte[2 + 2 + iv.length + 3];
            o[0] = 0x30; o[1] = (byte) (o.length - 2); o[2] = 4; o[3] = (byte) iv.length;
            System.arraycopy(iv, 0, o, 4, iv.length);
            o[4 + iv.length] = 2; o[5 + iv.length] = 1; o[6 + iv.length] = (byte) (tag / 8);
            return o;
        }
        byte[] o = new byte[2 + iv.length];
        o[0] = 4; o[1] = (byte) iv.length; System.arraycopy(iv, 0, o, 2, iv.length);
        return o;
    }
    @Override protected byte[] engineGetEncoded(String format) { return engineGetEncoded(); }
    @Override protected String engineToString() { return (gcm ? "GCM" : "AES") + " parameters"; }
    public static final class GCM extends Params { public GCM() { super(true); } }
    public static final class AES extends Params { public AES() { super(false); } }
}
