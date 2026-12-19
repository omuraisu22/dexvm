package android.app;
/** 覚えるだけ（実際にはダウンロードしない） */
public class DownloadManager {
    public static final String ACTION_DOWNLOAD_COMPLETE = "android.intent.action.DOWNLOAD_COMPLETE", EXTRA_DOWNLOAD_ID = "extra_download_id";
    public static final int STATUS_PENDING = 1, STATUS_RUNNING = 2, STATUS_PAUSED = 4, STATUS_SUCCESSFUL = 8, STATUS_FAILED = 16;
    private long next = 1;
    public DownloadManager() {}
    public long enqueue(Request r) { return next++; }
    public int remove(long... ids) { return ids.length; }
    public static class Request {
        public static final int VISIBILITY_VISIBLE = 0, VISIBILITY_VISIBLE_NOTIFY_COMPLETED = 1, VISIBILITY_HIDDEN = 2;
        public Request(android.net.Uri u) {}
        public Request setTitle(CharSequence t) { return this; }
        public Request setDescription(CharSequence t) { return this; }
        public Request setMimeType(String t) { return this; }
        public Request addRequestHeader(String k, String v) { return this; }
        public Request setNotificationVisibility(int v) { return this; }
        public Request setDestinationUri(android.net.Uri u) { return this; }
        public Request setDestinationInExternalPublicDir(String d, String s) { return this; }
        public Request setAllowedOverMetered(boolean b) { return this; }
        public Request setAllowedOverRoaming(boolean b) { return this; }
    }
    public static class Query {
        public Query setFilterById(long... ids) { return this; }
        public Query setFilterByStatus(int s) { return this; }
    }
}
