package android.media;
public final class AudioFocusRequest {
    private final int gain;
    AudioFocusRequest(int g) { gain = g; }
    public int getFocusGain() { return gain; }
    public static final class Builder {
        private int gain;
        public Builder(int g) { gain = g; }
        public Builder(AudioFocusRequest r) { gain = r.gain; }
        public Builder setFocusGain(int g) { gain = g; return this; }
        public Builder setAudioAttributes(AudioAttributes a) { return this; }
        public Builder setWillPauseWhenDucked(boolean b) { return this; }
        public Builder setAcceptsDelayedFocusGain(boolean b) { return this; }
        public Builder setOnAudioFocusChangeListener(AudioManager.OnAudioFocusChangeListener l) { return this; }
        public Builder setOnAudioFocusChangeListener(AudioManager.OnAudioFocusChangeListener l, android.os.Handler h) { return this; }
        public AudioFocusRequest build() { return new AudioFocusRequest(gain); }
    }
}
