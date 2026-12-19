package android.media.session;

import android.os.Bundle;
import java.util.ArrayList;
import java.util.List;

public final class PlaybackState implements android.os.Parcelable {
    public static final long ACTION_STOP = 1, ACTION_PAUSE = 2, ACTION_PLAY = 4, ACTION_REWIND = 8, ACTION_SKIP_TO_PREVIOUS = 16,
        ACTION_SKIP_TO_NEXT = 32, ACTION_FAST_FORWARD = 64, ACTION_SET_RATING = 128, ACTION_SEEK_TO = 256, ACTION_PLAY_PAUSE = 512,
        ACTION_PLAY_FROM_MEDIA_ID = 1024, ACTION_PLAY_FROM_SEARCH = 2048, ACTION_SKIP_TO_QUEUE_ITEM = 4096, ACTION_PLAY_FROM_URI = 8192,
        ACTION_PREPARE = 16384, ACTION_PREPARE_FROM_MEDIA_ID = 32768, ACTION_PREPARE_FROM_SEARCH = 65536, ACTION_PREPARE_FROM_URI = 131072,
        ACTION_SET_PLAYBACK_SPEED = 4194304;
    public static final int STATE_NONE = 0, STATE_STOPPED = 1, STATE_PAUSED = 2, STATE_PLAYING = 3, STATE_FAST_FORWARDING = 4,
        STATE_REWINDING = 5, STATE_BUFFERING = 6, STATE_ERROR = 7, STATE_CONNECTING = 8, STATE_SKIPPING_TO_PREVIOUS = 9,
        STATE_SKIPPING_TO_NEXT = 10, STATE_SKIPPING_TO_QUEUE_ITEM = 11;
    public static final long PLAYBACK_POSITION_UNKNOWN = -1;
    int state; long position, buffered, actions, activeId = -1, updateTime; float speed; CharSequence error; Bundle extras;
    List<CustomAction> custom = new ArrayList<>();
    PlaybackState() {}
    public int getState() { return state; }
    public long getPosition() { return position; }
    public long getBufferedPosition() { return buffered; }
    public float getPlaybackSpeed() { return speed; }
    public long getActions() { return actions; }
    public List<CustomAction> getCustomActions() { return custom; }
    public CharSequence getErrorMessage() { return error; }
    public long getLastPositionUpdateTime() { return updateTime; }
    public long getActiveQueueItemId() { return activeId; }
    public Bundle getExtras() { return extras; }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final Creator<PlaybackState> CREATOR = new Creator<PlaybackState>() {
        public PlaybackState createFromParcel(android.os.Parcel p) { return new PlaybackState(); }
        public PlaybackState[] newArray(int n) { return new PlaybackState[n]; }
    };
    public static final class Builder {
        private final PlaybackState s = new PlaybackState();
        public Builder() {}
        public Builder(PlaybackState o) { if (o != null) { s.state = o.state; s.position = o.position; s.buffered = o.buffered; s.actions = o.actions;
            s.activeId = o.activeId; s.updateTime = o.updateTime; s.speed = o.speed; s.error = o.error; s.extras = o.extras; s.custom.addAll(o.custom); } }
        public Builder setState(int st, long pos, float sp, long t) { s.state = st; s.position = pos; s.speed = sp; s.updateTime = t; return this; }
        public Builder setState(int st, long pos, float sp) { return setState(st, pos, sp, android.os.SystemClock.elapsedRealtime()); }
        public Builder setActions(long a) { s.actions = a; return this; }
        public Builder addCustomAction(CustomAction a) { s.custom.add(a); return this; }
        public Builder addCustomAction(String a, String n, int icon) { return addCustomAction(new CustomAction.Builder(a, n, icon).build()); }
        public Builder setBufferedPosition(long p) { s.buffered = p; return this; }
        public Builder setActiveQueueItemId(long id) { s.activeId = id; return this; }
        public Builder setErrorMessage(CharSequence e) { s.error = e; return this; }
        public Builder setExtras(Bundle b) { s.extras = b; return this; }
        public PlaybackState build() { return new Builder(s).s; }
    }
    public static final class CustomAction implements android.os.Parcelable {
        String action; CharSequence name; int icon; Bundle extras;
        CustomAction() {}
        public String getAction() { return action; }
        public CharSequence getName() { return name; }
        public int getIcon() { return icon; }
        public Bundle getExtras() { return extras; }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
        public static final Creator<CustomAction> CREATOR = new Creator<CustomAction>() {
            public CustomAction createFromParcel(android.os.Parcel p) { return new CustomAction(); }
            public CustomAction[] newArray(int n) { return new CustomAction[n]; }
        };
        public static final class Builder {
            private final CustomAction a = new CustomAction();
            public Builder(String action, CharSequence name, int icon) { a.action = action; a.name = name; a.icon = icon; }
            public Builder setExtras(Bundle b) { a.extras = b; return this; }
            public CustomAction build() { return a; }
        }
    }
}
