package android.hardware.display;
import android.view.Display;
public final class DisplayManager {
    public static final String DISPLAY_CATEGORY_PRESENTATION = "android.hardware.display.category.PRESENTATION";
    private final Display d = new Display();
    public DisplayManager() {}
    public Display getDisplay(int id) { return id == 0 ? d : null; }
    public Display[] getDisplays() { return new Display[] { d }; }
    public Display[] getDisplays(String c) { return c == null ? getDisplays() : new Display[0]; }
    public void registerDisplayListener(DisplayListener l, android.os.Handler h) {}
    public void unregisterDisplayListener(DisplayListener l) {}
    public interface DisplayListener {
        void onDisplayAdded(int id);
        void onDisplayRemoved(int id);
        void onDisplayChanged(int id);
    }
}
