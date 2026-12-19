package android.os;

/** Parcel から読めないとき（本物と同じ AndroidRuntimeException の子） */
public class BadParcelableException extends android.util.AndroidRuntimeException {
    public BadParcelableException(String msg) { super(msg); }
    public BadParcelableException(Exception cause) { super(cause); }
    public BadParcelableException(String msg, Throwable cause) { super(msg, cause); }
}
