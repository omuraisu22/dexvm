package android.content.pm;

public final class SigningInfo implements android.os.Parcelable {
    private final Signature[] sigs;
    public SigningInfo() { sigs = new Signature[0]; }
    public SigningInfo(Signature[] s) { sigs = s; }
    public boolean hasMultipleSigners() { return false; }
    public boolean hasPastSigningCertificates() { return false; }
    public Signature[] getSigningCertificateHistory() { return sigs.clone(); }
    public Signature[] getApkContentsSigners() { return sigs.clone(); }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
