package android.os;

import java.util.ArrayList;

/** 呼び返し先の一覧（DexVM はプロセスが 1 つなので、相手が死ぬことはない） */
public class RemoteCallbackList<E extends IInterface> {
    private final ArrayList<E> items = new ArrayList<>();
    private final ArrayList<Object> cookies = new ArrayList<>();
    private Object[] bItems, bCookies;
    private boolean killed;

    public RemoteCallbackList() {}

    public boolean register(E cb) { return register(cb, null); }
    public boolean register(E cb, Object cookie) {
        synchronized (items) {
            if (killed || cb == null) return false;
            int i = indexOf(cb);
            if (i >= 0) { cookies.set(i, cookie); return true; }
            items.add(cb); cookies.add(cookie); return true;
        }
    }
    public boolean unregister(E cb) {
        synchronized (items) {
            int i = indexOf(cb);
            if (i < 0) return false;
            items.remove(i); cookies.remove(i); return true;
        }
    }
    private int indexOf(E cb) {
        for (int i = 0; i < items.size(); i++) {
            E x = items.get(i);
            if (x == cb || (x != null && cb != null && x.asBinder() != null && x.asBinder() == cb.asBinder())) return i;
        }
        return -1;
    }
    public void kill() { synchronized (items) { items.clear(); cookies.clear(); killed = true; } }
    public void onCallbackDied(E cb) {}
    public void onCallbackDied(E cb, Object cookie) { onCallbackDied(cb); }
    public int beginBroadcast() {
        synchronized (items) { bItems = items.toArray(); bCookies = cookies.toArray(); return bItems.length; }
    }
    @SuppressWarnings("unchecked")
    public E getBroadcastItem(int i) { return (E) bItems[i]; }
    public Object getBroadcastCookie(int i) { return bCookies[i]; }
    public void finishBroadcast() { bItems = null; bCookies = null; }
    public int getRegisteredCallbackCount() { synchronized (items) { return items.size(); } }
    public E getRegisteredCallbackItem(int i) { synchronized (items) { return items.get(i); } }
    public Object getRegisteredCallbackCookie(int i) { synchronized (items) { return cookies.get(i); } }
}
