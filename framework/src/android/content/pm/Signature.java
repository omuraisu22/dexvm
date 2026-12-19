package android.content.pm;

public class Signature implements android.os.Parcelable {
    private final byte[] sig;
    public Signature(byte[] s) { sig = s.clone(); }
    public Signature(String hex) { int n = hex.length() / 2; sig = new byte[n]; for (int i = 0; i < n; i++) sig[i] = (byte) Integer.parseInt(hex.substring(i * 2, i * 2 + 2), 16); }
    public byte[] toByteArray() { return sig.clone(); }
    public char[] toChars() { char[] c = new char[sig.length * 2]; for (int i = 0; i < sig.length; i++) { c[i * 2] = Character.forDigit((sig[i] >> 4) & 15, 16); c[i * 2 + 1] = Character.forDigit(sig[i] & 15, 16); } return c; }
    public String toCharsString() { return new String(toChars()); }
    public boolean equals(Object o) { return o instanceof Signature && java.util.Arrays.equals(sig, ((Signature) o).sig); }
    public int hashCode() { return java.util.Arrays.hashCode(sig); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
