package android.view;

import android.content.Context;

/** 指の動きのしきい値など（値は px。DexVM では 1dp = 2px） */
public class ViewConfiguration {
    private static final ViewConfiguration I = new ViewConfiguration();
    public ViewConfiguration() {}
    public static ViewConfiguration get(Context c) { return I; }
    public int getScaledTouchSlop() { return 16; }
    public int getScaledPagingTouchSlop() { return 32; }
    public int getScaledDoubleTapSlop() { return 200; }
    public int getScaledWindowTouchSlop() { return 32; }
    public int getScaledMinimumFlingVelocity() { return 100; }
    public int getScaledMaximumFlingVelocity() { return 16000; }
    public int getScaledEdgeSlop() { return 24; }
    public int getScaledFadingEdgeLength() { return 24; }
    public int getScaledScrollBarSize() { return 8; }
    public int getScaledOverscrollDistance() { return 0; }
    public int getScaledOverflingDistance() { return 12; }
    public int getScaledHoverSlop() { return 8; }
    public int getScaledMinimumScalingSpan() { return 340; }
    public float getScaledHorizontalScrollFactor() { return 128; }
    public float getScaledVerticalScrollFactor() { return 128; }
    public boolean hasPermanentMenuKey() { return false; }
    public boolean shouldShowMenuShortcutsWhenKeyboardPresent() { return false; }
    public static int getTouchSlop() { return 8; }
    public static int getTapTimeout() { return 100; }
    public static int getJumpTapTimeout() { return 500; }
    public static int getDoubleTapTimeout() { return 300; }
    public static int getLongPressTimeout() { return 400; }
    public static int getKeyRepeatTimeout() { return 400; }
    public static int getKeyRepeatDelay() { return 50; }
    public static int getPressedStateDuration() { return 64; }
    public static int getScrollBarFadeDuration() { return 250; }
    public static int getScrollDefaultDelay() { return 300; }
    public static int getMinimumFlingVelocity() { return 50; }
    public static int getMaximumFlingVelocity() { return 8000; }
    public static int getEdgeSlop() { return 12; }
    public static int getFadingEdgeLength() { return 12; }
    public static int getScrollBarSize() { return 4; }
    public static long getZoomControlsTimeout() { return 3000; }
    public static long getGlobalActionKeyTimeout() { return 500; }
    public static float getScrollFriction() { return 0.015f; }
    public static long getDefaultActionModeHideDuration() { return 2000; }
    public static int getMultiPressTimeout() { return 300; }
}
