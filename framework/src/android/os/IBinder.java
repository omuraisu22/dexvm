package android.os;
public interface IBinder {
    int FIRST_CALL_TRANSACTION = 1, LAST_CALL_TRANSACTION = 0xffffff, FLAG_ONEWAY = 1;
    default boolean isBinderAlive() { return true; }
    default boolean pingBinder() { return true; }
    default IInterface queryLocalInterface(String d) { return null; }
    default String getInterfaceDescriptor() { return null; }
    default void linkToDeath(DeathRecipient r, int f) {}
    default boolean unlinkToDeath(DeathRecipient r, int f) { return true; }
    interface DeathRecipient { void binderDied(); }
}
