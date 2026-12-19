package android.view;
public class KeyEvent extends InputEvent {
    public static final int ACTION_DOWN = 0, ACTION_UP = 1, ACTION_MULTIPLE = 2;
    public static final int KEYCODE_UNKNOWN = 0, KEYCODE_SOFT_LEFT = 1, KEYCODE_HOME = 3, KEYCODE_BACK = 4, KEYCODE_CALL = 5, KEYCODE_0 = 7, KEYCODE_9 = 16,
        KEYCODE_STAR = 17, KEYCODE_POUND = 18, KEYCODE_DPAD_UP = 19, KEYCODE_DPAD_DOWN = 20, KEYCODE_DPAD_LEFT = 21, KEYCODE_DPAD_RIGHT = 22,
        KEYCODE_DPAD_CENTER = 23, KEYCODE_VOLUME_UP = 24, KEYCODE_VOLUME_DOWN = 25, KEYCODE_POWER = 26, KEYCODE_CAMERA = 27, KEYCODE_A = 29, KEYCODE_Z = 54,
        KEYCODE_COMMA = 55, KEYCODE_PERIOD = 56, KEYCODE_TAB = 61, KEYCODE_SPACE = 62, KEYCODE_ENTER = 66, KEYCODE_DEL = 67, KEYCODE_MENU = 82,
        KEYCODE_SEARCH = 84, KEYCODE_MEDIA_PLAY_PAUSE = 85, KEYCODE_MEDIA_STOP = 86, KEYCODE_MEDIA_NEXT = 87, KEYCODE_MEDIA_PREVIOUS = 88,
        KEYCODE_MEDIA_REWIND = 89, KEYCODE_MEDIA_FAST_FORWARD = 90, KEYCODE_MUTE = 91, KEYCODE_PAGE_UP = 92, KEYCODE_PAGE_DOWN = 93,
        KEYCODE_BUTTON_A = 96, KEYCODE_BUTTON_B = 97, KEYCODE_BUTTON_SELECT = 109, KEYCODE_BUTTON_START = 108, KEYCODE_ESCAPE = 111,
        KEYCODE_FORWARD_DEL = 112, KEYCODE_CTRL_LEFT = 113, KEYCODE_CTRL_RIGHT = 114, KEYCODE_MOVE_HOME = 122, KEYCODE_MOVE_END = 123,
        KEYCODE_MEDIA_PLAY = 126, KEYCODE_MEDIA_PAUSE = 127, KEYCODE_MEDIA_CLOSE = 128, KEYCODE_MEDIA_EJECT = 129, KEYCODE_MEDIA_RECORD = 130,
        KEYCODE_F1 = 131, KEYCODE_NUMPAD_ENTER = 160, KEYCODE_VOLUME_MUTE = 164, KEYCODE_INFO = 165, KEYCODE_CHANNEL_UP = 166, KEYCODE_CHANNEL_DOWN = 167,
        KEYCODE_HEADSETHOOK = 79, KEYCODE_FOCUS = 80, KEYCODE_NOTIFICATION = 83, KEYCODE_DVR = 173, KEYCODE_MEDIA_AUDIO_TRACK = 222,
        KEYCODE_MEDIA_SKIP_FORWARD = 272, KEYCODE_MEDIA_SKIP_BACKWARD = 273, KEYCODE_MEDIA_STEP_FORWARD = 274, KEYCODE_MEDIA_STEP_BACKWARD = 275,
        KEYCODE_SHIFT_LEFT = 59, KEYCODE_SHIFT_RIGHT = 60, KEYCODE_ALT_LEFT = 57, KEYCODE_ALT_RIGHT = 58, KEYCODE_SYM = 63, KEYCODE_NUM = 78,
        KEYCODE_BUTTON_X = 99, KEYCODE_BUTTON_Y = 100, KEYCODE_BUTTON_L1 = 102, KEYCODE_BUTTON_R1 = 103, KEYCODE_PLUS = 81, KEYCODE_MINUS = 69,
        KEYCODE_EQUALS = 70, KEYCODE_SLASH = 76, KEYCODE_AT = 77, KEYCODE_F = 34, KEYCODE_N = 42, KEYCODE_P = 44, KEYCODE_K = 39, KEYCODE_J = 38, KEYCODE_L = 40, KEYCODE_M = 41, KEYCODE_C = 31, KEYCODE_I = 37, KEYCODE_S = 47, KEYCODE_X = 52, KEYCODE_V = 50;
    public static final int META_SHIFT_ON = 1, META_ALT_ON = 2, META_SYM_ON = 4, META_CTRL_ON = 0x1000, META_META_ON = 0x10000, META_FUNCTION_ON = 8,
        META_CAPS_LOCK_ON = 0x100000, META_NUM_LOCK_ON = 0x200000, META_SCROLL_LOCK_ON = 0x400000, META_SHIFT_MASK = 0xc1, META_ALT_MASK = 0x32,
        META_CTRL_MASK = 0x7000, META_META_MASK = 0x70000;
    public static final int FLAG_SOFT_KEYBOARD = 2, FLAG_KEEP_TOUCH_MODE = 4, FLAG_FROM_SYSTEM = 8, FLAG_EDITOR_ACTION = 16, FLAG_CANCELED = 32,
        FLAG_LONG_PRESS = 128, FLAG_TRACKING = 512, FLAG_CANCELED_LONG_PRESS = 256;
    private final int action, code, repeat, meta, flags, source;
    private final long down, time;
    public KeyEvent(int action, int code) { this(0, 0, action, code, 0, 0, 0, 0, 0, 0x101); }
    public KeyEvent(long down, long time, int action, int code, int repeat) { this(down, time, action, code, repeat, 0, 0, 0, 0, 0x101); }
    public KeyEvent(long down, long time, int action, int code, int repeat, int meta) { this(down, time, action, code, repeat, meta, 0, 0, 0, 0x101); }
    public KeyEvent(long down, long time, int action, int code, int repeat, int meta, int dev, int scan) { this(down, time, action, code, repeat, meta, dev, scan, 0, 0x101); }
    public KeyEvent(long down, long time, int action, int code, int repeat, int meta, int dev, int scan, int flags) { this(down, time, action, code, repeat, meta, dev, scan, flags, 0x101); }
    public KeyEvent(long down, long time, int action, int code, int repeat, int meta, int dev, int scan, int flags, int source) {
        this.down = down; this.time = time; this.action = action; this.code = code; this.repeat = repeat; this.meta = meta; this.flags = flags; this.source = source;
    }
    public KeyEvent(KeyEvent o) { this(o.down, o.time, o.action, o.code, o.repeat, o.meta, 0, 0, o.flags, o.source); }
    public KeyEvent(long time, String chars, int dev, int flags) { this(time, time, ACTION_MULTIPLE, 0, 0, 0, dev, 0, flags, 0x101); }
    public static KeyEvent changeAction(KeyEvent e, int a) { return new KeyEvent(e.down, e.time, a, e.code, e.repeat, e.meta, 0, 0, e.flags, e.source); }
    public static KeyEvent changeTimeRepeat(KeyEvent e, long t, int r) { return new KeyEvent(e.down, t, e.action, e.code, r, e.meta, 0, 0, e.flags, e.source); }
    public final int getAction() { return action; }
    public final int getKeyCode() { return code; }
    public final int getRepeatCount() { return repeat; }
    public final int getMetaState() { return meta; }
    public final int getModifiers() { return meta & 0x77037; }
    public final int getFlags() { return flags; }
    public final int getSource() { return source; }
    public final int getDeviceId() { return -1; }
    public final int getScanCode() { return 0; }
    public final long getDownTime() { return down; }
    public final long getEventTime() { return time; }
    public final boolean isCanceled() { return (flags & FLAG_CANCELED) != 0; }
    public final boolean isLongPress() { return (flags & FLAG_LONG_PRESS) != 0; }
    public final boolean isTracking() { return false; }
    public final void startTracking() {}
    public final boolean isShiftPressed() { return (meta & META_SHIFT_ON) != 0; }
    public final boolean isAltPressed() { return (meta & META_ALT_ON) != 0; }
    public final boolean isCtrlPressed() { return (meta & META_CTRL_ON) != 0; }
    public final boolean isMetaPressed() { return (meta & META_META_ON) != 0; }
    public final boolean isFunctionPressed() { return false; }
    public final boolean isSymPressed() { return false; }
    public final boolean isCapsLockOn() { return false; }
    public final boolean isNumLockOn() { return false; }
    public final boolean isPrintingKey() { return getUnicodeChar() != 0; }
    public final boolean hasNoModifiers() { return getModifiers() == 0; }
    public final boolean hasModifiers(int m) { return getModifiers() == m; }
    public static boolean metaStateHasNoModifiers(int m) { return (m & 0x77037) == 0; }
    public static boolean metaStateHasModifiers(int m, int x) { return (m & 0x77037) == x; }
    public static int normalizeMetaState(int m) { return m; }
    public static boolean isModifierKey(int k) { return k >= 57 && k <= 60 || k == 113 || k == 114 || k == 117 || k == 118 || k == 63 || k == 78; }
    public static boolean isGamepadButton(int k) { return k >= 96 && k <= 110; }
    public static boolean isMediaSessionKey(int k) { return k == 85 || k == 86 || k == 87 || k == 88 || k == 89 || k == 90 || k == 126 || k == 127 || k == 130 || k == 79 || k == 91; }
    public final boolean isSystem() { return code == KEYCODE_HOME || code == KEYCODE_BACK || code == KEYCODE_MENU || code == KEYCODE_VOLUME_UP || code == KEYCODE_VOLUME_DOWN; }
    public int getUnicodeChar() { return getUnicodeChar(meta); }
    public int getUnicodeChar(int m) {
        if (code >= KEYCODE_A && code <= KEYCODE_Z) return ((m & META_SHIFT_ON) != 0 ? 'A' : 'a') + code - KEYCODE_A;
        if (code >= KEYCODE_0 && code <= KEYCODE_9) return '0' + code - KEYCODE_0;
        if (code == KEYCODE_SPACE) return ' ';
        if (code == KEYCODE_ENTER) return '\n';
        return 0;
    }
    public char getDisplayLabel() { return (char) Character.toUpperCase(getUnicodeChar()); }
    public char getNumber() { return code >= KEYCODE_0 && code <= KEYCODE_9 ? (char) ('0' + code - KEYCODE_0) : 0; }
    public final KeyCharacterMap getKeyCharacterMap() { return KeyCharacterMap.load(-1); }
    public static String keyCodeToString(int k) { return "KEYCODE_" + k; }
    public static int keyCodeFromString(String s) { return 0; }
    public static int getMaxKeyCode() { return 316; }
    public final boolean dispatch(Callback r, DispatcherState s, Object t) {
        switch (action) { case ACTION_DOWN: return r.onKeyDown(code, this); case ACTION_UP: return r.onKeyUp(code, this); default: return r.onKeyMultiple(code, repeat, this); }
    }
    public String toString() { return "KeyEvent { action=" + action + ", keyCode=" + code + " }"; }
    public void writeToParcel(android.os.Parcel p, int f) {}
    public static final android.os.Parcelable.Creator<KeyEvent> CREATOR = new android.os.Parcelable.Creator<KeyEvent>() {
        public KeyEvent createFromParcel(android.os.Parcel p) { return new KeyEvent(0, 0); }
        public KeyEvent[] newArray(int n) { return new KeyEvent[n]; }
    };
    public interface Callback {
        boolean onKeyDown(int k, KeyEvent e);
        boolean onKeyLongPress(int k, KeyEvent e);
        boolean onKeyUp(int k, KeyEvent e);
        boolean onKeyMultiple(int k, int n, KeyEvent e);
    }
    public static class DispatcherState {
        public void reset() {}
        public void reset(Object t) {}
        public void startTracking(KeyEvent e, Object t) {}
        public boolean isTracking(KeyEvent e) { return false; }
        public void performedLongPress(KeyEvent e) {}
        public void handleUpEvent(KeyEvent e) {}
    }
}
