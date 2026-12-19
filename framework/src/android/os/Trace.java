package android.os;
public final class Trace {
    private Trace() {}
    public static boolean isEnabled() { return false; }
    public static void beginSection(String n) {}
    public static void endSection() {}
    public static void beginAsyncSection(String n, int c) {}
    public static void endAsyncSection(String n, int c) {}
    public static void setCounter(String n, long v) {}
}
