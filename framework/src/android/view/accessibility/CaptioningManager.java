package android.view.accessibility;
public class CaptioningManager {
    public CaptioningManager() {}
    public boolean isEnabled() { return false; }
    public boolean isSystemAudioCaptioningEnabled() { return false; }
    public float getFontScale() { return 1f; }
    public java.util.Locale getLocale() { return null; }
    public CaptionStyle getUserStyle() { return CaptionStyle.DEFAULT; }
    public void addCaptioningChangeListener(CaptioningChangeListener l) {}
    public void removeCaptioningChangeListener(CaptioningChangeListener l) {}
    public static abstract class CaptioningChangeListener {
        public void onEnabledChanged(boolean e) {}
        public void onUserStyleChanged(CaptionStyle s) {}
        public void onLocaleChanged(java.util.Locale l) {}
        public void onFontScaleChanged(float f) {}
    }
    public static final class CaptionStyle {
        public static final int EDGE_TYPE_UNSPECIFIED = -1, EDGE_TYPE_NONE = 0, EDGE_TYPE_OUTLINE = 1, EDGE_TYPE_DROP_SHADOW = 2, EDGE_TYPE_RAISED = 3, EDGE_TYPE_DEPRESSED = 4;
        public static final CaptionStyle DEFAULT = new CaptionStyle();
        public final int foregroundColor = 0xffffffff, backgroundColor = 0xff000000, edgeType = EDGE_TYPE_NONE, edgeColor = 0xff000000, windowColor = 0;
        public boolean hasForegroundColor() { return false; }
        public boolean hasBackgroundColor() { return false; }
        public boolean hasEdgeType() { return false; }
        public boolean hasEdgeColor() { return false; }
        public boolean hasWindowColor() { return false; }
        public android.graphics.Typeface getTypeface() { return null; }
    }
}
