package android.content;

public final class UriPermission {
    private final android.net.Uri uri;
    UriPermission(android.net.Uri u) { uri = u; }
    public android.net.Uri getUri() { return uri; }
    public boolean isReadPermission() { return true; }
    public boolean isWritePermission() { return true; }
    public long getPersistedTime() { return 0; }
}
