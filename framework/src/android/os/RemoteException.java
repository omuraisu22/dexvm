package android.os;
public class RemoteException extends android.util.AndroidException {
    public RemoteException() {}
    public RemoteException(String m) { super(m); }
    public RuntimeException rethrowFromSystemServer() { return new RuntimeException(this); }
    public RuntimeException rethrowAsRuntimeException() { return new RuntimeException(this); }
}
