package android.os;
public class Vibrator {
    public Vibrator() {}
    public boolean hasVibrator() { return false; }
    public boolean hasAmplitudeControl() { return false; }
    public void vibrate(long ms) {}
    public void vibrate(long[] p, int r) {}
    public void vibrate(VibrationEffect e) {}
    public void vibrate(VibrationEffect e, android.media.AudioAttributes a) {}
    public void cancel() {}
}
