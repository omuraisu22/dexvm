package com.example.exo;

import android.app.Activity;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.view.SurfaceView;
import android.widget.TextView;
import com.google.android.exoplayer2.ExoPlayer;
import com.google.android.exoplayer2.MediaItem;
import com.google.android.exoplayer2.PlaybackException;
import com.google.android.exoplayer2.Player;
import com.google.android.exoplayer2.Timeline;
import com.google.android.exoplayer2.source.ConcatenatingMediaSource;
import com.google.android.exoplayer2.source.MediaSource;
import com.google.android.exoplayer2.source.MergingMediaSource;
import com.google.android.exoplayer2.source.ProgressiveMediaSource;
import com.google.android.exoplayer2.source.dash.DashMediaSource;
import com.google.android.exoplayer2.source.dash.manifest.DashManifest;
import com.google.android.exoplayer2.source.dash.manifest.DashManifestParser;
import com.google.android.exoplayer2.upstream.DefaultDataSource;
import com.google.android.exoplayer2.video.VideoSize;
import java.io.ByteArrayInputStream;

public class MainActivity extends Activity {
    // 動画は APK の中（assets/）。iPad でも試験のサーバーなしで再生できる
    static final String BASE = "asset:///";
    ExoPlayer p;
    TextView st;
    final Handler h = new Handler();
    String events = "";

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.main);
        st = findViewById(R.id.state);
        p = new ExoPlayer.Builder(this).build();
        SurfaceView sv = findViewById(R.id.surface);
        p.setVideoSurfaceHolder(sv.getHolder());
        p.addListener(new Player.Listener() {
            @Override public void onPlaybackStateChanged(int s) { events += "S" + s + " "; show(); }
            @Override public void onIsPlayingChanged(boolean pl) { events += (pl ? "P " : "p "); show(); }
            @Override public void onTimelineChanged(Timeline t, int r) { events += "T" + t.getWindowCount() + " "; show(); }
            @Override public void onVideoSizeChanged(VideoSize v) { events += "V" + v.width + "x" + v.height + " "; show(); }
            @Override public void onPlayerError(PlaybackException e) { events += "E(" + e.getMessage() + ") "; show(); }
        });
        findViewById(R.id.dash).setOnClickListener(v -> play(dash()));
        findViewById(R.id.file).setOnClickListener(v -> play(new ProgressiveMediaSource.Factory(new DefaultDataSource.Factory(this))
            .createMediaSource(new MediaItem.Builder().setUri(Uri.parse(BASE + "p.mp4")).setTag("file").build())));
        findViewById(R.id.pp).setOnClickListener(v -> p.setPlayWhenReady(!p.getPlayWhenReady()));
        findViewById(R.id.seek).setOnClickListener(v -> p.seekTo(12000));
        tick();
    }

    void play(MediaSource s) {
        ConcatenatingMediaSource c = new ConcatenatingMediaSource();
        c.addMediaSource(s);
        p.setMediaSource(c);
        p.prepare();
        p.setPlayWhenReady(true);
    }

    static String mpd(String file, String mime, String codecs, String kind, String init, String idx, String extra) {
        return "<?xml version=\"1.0\"?><MPD xmlns=\"urn:mpeg:dash:schema:mpd:2011\" profiles=\"urn:mpeg:dash:profile:isoff-on-demand:2011\" type=\"static\" mediaPresentationDuration=\"PT20S\" minBufferTime=\"PT1.5S\">"
            + "<Period><AdaptationSet mimeType=\"" + mime + "\" contentType=\"" + kind + "\"><Representation id=\"0\" codecs=\"" + codecs + "\" bandwidth=\"300000\"" + extra + ">"
            + "<BaseURL>" + BASE + file + "</BaseURL><SegmentBase indexRange=\"" + idx + "\"><Initialization range=\"" + init + "\"/></SegmentBase>"
            + "</Representation></AdaptationSet></Period></MPD>";
    }

    MediaSource dashOne(String xml, String tag) {
        try {
            DashManifest m = new DashManifestParser().parse(Uri.parse(BASE), new ByteArrayInputStream(xml.getBytes("UTF-8")));
            return new DashMediaSource.Factory(new DefaultDataSource.Factory(this)).createMediaSource(m,
                new MediaItem.Builder().setUri(Uri.parse(BASE + tag)).setMimeType("application/dash+xml").setTag(tag).build());
        } catch (Exception e) { throw new RuntimeException(e); }
    }

    MediaSource dash() {
        // H.264（baseline）と AAC。どの iPad でも変換できる形
        MediaSource v = dashOne(mpd("v.mp4", "video/mp4", "avc1.42C00D", "video", "0-772", "773-1052", " width=\"320\" height=\"240\""), "v");
        MediaSource a = dashOne(mpd("a.mp4", "audio/mp4", "mp4a.40.2", "audio", "0-728", "729-1008", " audioSamplingRate=\"48000\""), "a");
        return new MergingMediaSource(true, v, a);
    }

    void show() {
        st.setText("state=" + p.getPlaybackState() + " pos=" + p.getCurrentPosition() + " dur=" + p.getDuration() + " playing=" + p.isPlaying()
            + " idx=" + p.getCurrentMediaItemIndex() + " | " + events);
    }
    void tick() { show(); h.postDelayed(this::tick, 500); }
}
