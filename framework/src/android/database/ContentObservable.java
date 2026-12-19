package android.database;
public class ContentObservable extends Observable<ContentObserver> {
    public void dispatchChange(boolean self, android.net.Uri uri) { synchronized (mObservers) { for (ContentObserver o : mObservers) if (!self || o.deliverSelfNotifications()) o.dispatchChange(self, uri); } }
    public void notifyChange(boolean self) { synchronized (mObservers) { for (ContentObserver o : mObservers) o.onChange(self, null); } }
}
