package android.text;
public class Annotation implements ParcelableSpan {
    private final String key, value;
    public Annotation(String k, String v) { key = k; value = v; }
    public String getKey() { return key; }
    public String getValue() { return value; }
    public int getSpanTypeId() { return 18; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
