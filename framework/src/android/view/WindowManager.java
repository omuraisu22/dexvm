package android.view;

public interface WindowManager extends ViewManager {
    Display getDefaultDisplay();
    void removeViewImmediate(View v);
    default WindowMetrics getCurrentWindowMetrics() { return new WindowMetrics(); }
    default WindowMetrics getMaximumWindowMetrics() { return new WindowMetrics(); }
    class BadTokenException extends RuntimeException { public BadTokenException() {} public BadTokenException(String m) { super(m); } }
    /** 窓の決まり（本物と同じ欄。DexVM の画面は 1 つなので、覚えておくだけのものが多い） */
    class LayoutParams extends ViewGroup.LayoutParams implements android.os.Parcelable {
        public static final int TYPE_BASE_APPLICATION = 1, TYPE_APPLICATION = 2, TYPE_APPLICATION_STARTING = 3,
            FIRST_SUB_WINDOW = 1000, TYPE_APPLICATION_PANEL = 1000, TYPE_APPLICATION_MEDIA = 1001, TYPE_APPLICATION_SUB_PANEL = 1002,
            TYPE_APPLICATION_ATTACHED_DIALOG = 1003, FIRST_SYSTEM_WINDOW = 2000, TYPE_STATUS_BAR = 2000, TYPE_PHONE = 2002,
            TYPE_SYSTEM_ALERT = 2003, TYPE_TOAST = 2005, TYPE_SYSTEM_OVERLAY = 2006, TYPE_SYSTEM_ERROR = 2010,
            TYPE_INPUT_METHOD = 2011, TYPE_APPLICATION_OVERLAY = 2038;
        public static final int FLAG_ALLOW_LOCK_WHILE_SCREEN_ON = 1, FLAG_DIM_BEHIND = 2, FLAG_BLUR_BEHIND = 4, FLAG_NOT_FOCUSABLE = 8,
            FLAG_NOT_TOUCHABLE = 16, FLAG_NOT_TOUCH_MODAL = 32, FLAG_TOUCHABLE_WHEN_WAKING = 64, FLAG_KEEP_SCREEN_ON = 128,
            FLAG_LAYOUT_IN_SCREEN = 256, FLAG_LAYOUT_NO_LIMITS = 512, FLAG_FULLSCREEN = 1024, FLAG_FORCE_NOT_FULLSCREEN = 2048,
            FLAG_DITHER = 4096, FLAG_SECURE = 8192, FLAG_SCALED = 16384, FLAG_IGNORE_CHEEK_PRESSES = 32768,
            FLAG_LAYOUT_INSET_DECOR = 65536, FLAG_ALT_FOCUSABLE_IM = 131072, FLAG_WATCH_OUTSIDE_TOUCH = 262144,
            FLAG_SHOW_WHEN_LOCKED = 524288, FLAG_SHOW_WALLPAPER = 1048576, FLAG_TURN_SCREEN_ON = 2097152,
            FLAG_DISMISS_KEYGUARD = 4194304, FLAG_SPLIT_TOUCH = 8388608, FLAG_HARDWARE_ACCELERATED = 16777216,
            FLAG_LAYOUT_IN_OVERSCAN = 33554432, FLAG_TRANSLUCENT_STATUS = 67108864, FLAG_TRANSLUCENT_NAVIGATION = 134217728,
            FLAG_LOCAL_FOCUS_MODE = 268435456, FLAG_LAYOUT_ATTACHED_IN_DECOR = 1073741824, FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS = 0x80000000;
        public static final int SOFT_INPUT_STATE_UNSPECIFIED = 0, SOFT_INPUT_STATE_UNCHANGED = 1, SOFT_INPUT_STATE_HIDDEN = 2,
            SOFT_INPUT_STATE_ALWAYS_HIDDEN = 3, SOFT_INPUT_STATE_VISIBLE = 4, SOFT_INPUT_STATE_ALWAYS_VISIBLE = 5,
            SOFT_INPUT_MASK_STATE = 15, SOFT_INPUT_ADJUST_UNSPECIFIED = 0, SOFT_INPUT_ADJUST_RESIZE = 16, SOFT_INPUT_ADJUST_PAN = 32,
            SOFT_INPUT_ADJUST_NOTHING = 48, SOFT_INPUT_MASK_ADJUST = 240, SOFT_INPUT_IS_FORWARD_NAVIGATION = 256;
        public static final float BRIGHTNESS_OVERRIDE_NONE = -1f, BRIGHTNESS_OVERRIDE_OFF = 0f, BRIGHTNESS_OVERRIDE_FULL = 1f;
        public static final int LAYOUT_IN_DISPLAY_CUTOUT_MODE_DEFAULT = 0, LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES = 1,
            LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER = 2, LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS = 3;
        public static final int ROTATION_ANIMATION_ROTATE = 0, ROTATION_ANIMATION_CROSSFADE = 1, ROTATION_ANIMATION_JUMPCUT = 2,
            ROTATION_ANIMATION_SEAMLESS = 3;
        public static final int SCREEN_ORIENTATION_CHANGED = 1024, SCREEN_BRIGHTNESS_CHANGED = 2048;
        public int flags, softInputMode, gravity, x, y, type = TYPE_APPLICATION, format, windowAnimations;
        public float dimAmount = 1f, alpha = 1f, horizontalMargin, verticalMargin, horizontalWeight, verticalWeight;
        public float screenBrightness = BRIGHTNESS_OVERRIDE_NONE, buttonBrightness = BRIGHTNESS_OVERRIDE_NONE;
        public float preferredRefreshRate;
        public int preferredDisplayModeId, screenOrientation = -1, systemUiVisibility, layoutInDisplayCutoutMode,
            rotationAnimation = ROTATION_ANIMATION_ROTATE, memoryType;
        public android.os.IBinder token;
        public String packageName;
        private CharSequence title = "";
        public LayoutParams() { super(-1, -1); }
        public LayoutParams(int type) { super(-1, -1); this.type = type; }
        public LayoutParams(int type, int flags) { this(type); this.flags = flags; }
        public LayoutParams(int type, int flags, int format) { this(type, flags); this.format = format; }
        public LayoutParams(int w, int h, int type, int flags, int format) { super(w, h); this.type = type; this.flags = flags; this.format = format; }
        public LayoutParams(int w, int h, int x, int y, int type, int flags, int format) { this(w, h, type, flags, format); this.x = x; this.y = y; }
        public final void setTitle(CharSequence t) { title = t == null ? "" : t; }
        public final CharSequence getTitle() { return title; }
        public void setFitInsetsTypes(int t) {}
        public void setFitInsetsSides(int s) {}
        public void setFitInsetsIgnoringVisibility(boolean b) {}
        public void setBlurBehindRadius(int r) {}
        public int getBlurBehindRadius() { return 0; }
        public void setColorMode(int m) {}
        public int getColorMode() { return 0; }
        public final int copyFrom(LayoutParams o) {
            int changes = 0;
            if (o.screenBrightness != screenBrightness) changes |= SCREEN_BRIGHTNESS_CHANGED;
            if (o.screenOrientation != screenOrientation) changes |= SCREEN_ORIENTATION_CHANGED;
            width = o.width; height = o.height; flags = o.flags; softInputMode = o.softInputMode; gravity = o.gravity;
            x = o.x; y = o.y; type = o.type; format = o.format; windowAnimations = o.windowAnimations;
            dimAmount = o.dimAmount; alpha = o.alpha; horizontalMargin = o.horizontalMargin; verticalMargin = o.verticalMargin;
            horizontalWeight = o.horizontalWeight; verticalWeight = o.verticalWeight; screenBrightness = o.screenBrightness;
            buttonBrightness = o.buttonBrightness; preferredRefreshRate = o.preferredRefreshRate; preferredDisplayModeId = o.preferredDisplayModeId;
            screenOrientation = o.screenOrientation; systemUiVisibility = o.systemUiVisibility;
            layoutInDisplayCutoutMode = o.layoutInDisplayCutoutMode; rotationAnimation = o.rotationAnimation;
            token = o.token; packageName = o.packageName; title = o.title;
            return changes;
        }
        public static boolean mayUseInputMethod(int flags) { return (flags & (FLAG_NOT_FOCUSABLE | FLAG_ALT_FOCUSABLE_IM)) == 0; }
        public int describeContents() { return 0; }
        public void writeToParcel(android.os.Parcel p, int f) {}
        public static final Creator<LayoutParams> CREATOR = new Creator<LayoutParams>() {
            public LayoutParams createFromParcel(android.os.Parcel p) { return new LayoutParams(); }
            public LayoutParams[] newArray(int n) { return new LayoutParams[n]; }
        };
        public String toString() { return "WM.LayoutParams{type=" + type + " flags=0x" + Integer.toHexString(flags) + " brightness=" + screenBrightness + "}"; }
    }
}
