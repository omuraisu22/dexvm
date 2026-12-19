package android.media;

/** 暗号を解く道具（DexVM には無い） */
public final class MediaDescrambler implements AutoCloseable {
    public MediaDescrambler(int caSystemId) throws UnsupportedCasException { throw new UnsupportedCasException("DexVM: not supported"); }
    public boolean requiresSecureDecoderComponent(String mime) { return false; }
    public void close() {}
    public static class UnsupportedCasException extends Exception { public UnsupportedCasException(String m) { super(m); } }
}
