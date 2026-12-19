package android.util;

/** Android の実行時の例外の土台（本物と同じ） */
public class AndroidRuntimeException extends RuntimeException {
    public AndroidRuntimeException() {}
    public AndroidRuntimeException(String name) { super(name); }
    public AndroidRuntimeException(String name, Throwable cause) { super(name, cause); }
    public AndroidRuntimeException(Exception cause) { super(cause); }
}
