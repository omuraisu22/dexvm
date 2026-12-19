package dexvm.sys;

import android.graphics.Point;
import android.hardware.display.IDisplayManager;
import android.hardware.display.IDisplayManagerCallback;
import android.view.Display;
import android.view.DisplayInfo;
import android.view.Surface;
import android.view.SurfaceControl;

/** 本物の DisplayManagerService の代わり。画面は 1 枚（Apps.configuration と同じ大きさ・密度、60Hz） */
public abstract class DisplayManagerService extends DisplayManagerServiceDefaults {
    protected DisplayManagerService() { super(Grant.ALL); }
    static DisplayInfo info() {
        android.content.res.Configuration c = Apps.configuration();
        float density = c.densityDpi / 160f;
        int w = Math.round(c.screenWidthDp * density), h = Math.round(c.screenHeightDp * density);
        DisplayInfo d = new DisplayInfo();
        d.displayId = Display.DEFAULT_DISPLAY;
        d.layerStack = 0;
        d.displayGroupId = 0;
        d.type = Display.TYPE_INTERNAL;
        d.name = "DexVM";
        d.uniqueId = "local:0";
        d.flags = Display.FLAG_SECURE | Display.FLAG_SUPPORTS_PROTECTED_BUFFERS | Display.FLAG_TRUSTED;
        d.appWidth = d.logicalWidth = w;
        d.appHeight = d.logicalHeight = h;
        d.smallestNominalAppWidth = d.largestNominalAppWidth = Math.min(w, h);
        d.smallestNominalAppHeight = d.largestNominalAppHeight = Math.max(w, h);
        d.logicalDensityDpi = c.densityDpi;
        d.physicalXDpi = d.physicalYDpi = c.densityDpi;
        d.rotation = Surface.ROTATION_0;
        d.modeId = d.defaultModeId = d.userPreferredModeId = 1;
        d.supportedModes = new Display.Mode[] { new Display.Mode(1, w, h, 60f) };
        d.renderFrameRate = 60f;
        d.supportedRefreshRates = new float[] { 60f };
        d.appVsyncOffsetNanos = 0;
        d.presentationDeadlineNanos = 16_666_666L;
        d.state = Display.STATE_ON;
        d.committedState = Display.STATE_ON;
        d.colorMode = 0;
        d.supportedColorModes = new int[] { 0 };
        d.hdrCapabilities = new Display.HdrCapabilities();
        d.userDisabledHdrTypes = new int[0];
        d.layoutLimitedRefreshRate = new SurfaceControl.RefreshRateRange(0f, 60f);
        d.thermalRefreshRateThrottling = new android.util.SparseArray<>();
        d.brightnessMinimum = 0f; d.brightnessMaximum = 1f; d.brightnessDefault = 0.5f; d.brightnessDim = 0.05f;
        d.hdrSdrRatio = Float.NaN;
        d.removeMode = Display.REMOVE_MODE_MOVE_CONTENT_TO_PRIMARY;
        d.ownerUid = 0;
        d.canHostTasks = true;
        d.installOrientation = Surface.ROTATION_0;
        return d;
    }
    @Override public DisplayInfo getDisplayInfo(int displayId) { return displayId == Display.DEFAULT_DISPLAY ? info() : null; }
    @Override public int[] getDisplayIds(boolean includeDisabled) { return new int[] { Display.DEFAULT_DISPLAY }; }
    @Override public void registerCallback(IDisplayManagerCallback cb) {}
    @Override public void registerCallbackWithEventMask(IDisplayManagerCallback cb, long mask) {}
    @Override public Point getStableDisplaySize() { DisplayInfo d = info(); return new Point(d.logicalWidth, d.logicalHeight); }
    @Override public Display.Mode getUserPreferredDisplayMode(int displayId) { return null; }
    @Override public Display.Mode getSystemPreferredDisplayMode(int displayId) { return info().supportedModes[0]; }
    @Override public int getPreferredWideGamutColorSpaceId() { return 0; }
    @Override public boolean isUidPresentOnDisplay(int uid, int displayId) { return true; }
    /** 重ねて表示する仕組み（ハードウェアのオーバーレイ）は無い */
    @Override public android.hardware.OverlayProperties getOverlaySupport() { return null; }

    // ---- step49: 残り（明るさはいつも真ん中・HDR は無い） ----
    @Override public float getBrightness(int displayId) { return 0.5f; }
    @Override public float getDefaultDozeBrightness(int displayId) { return 0.1f; }
    @Override public int getRefreshRateSwitchingType() { return 1; }   // SWITCHING_TYPE_WITHIN_GROUPS
    @Override public boolean isMinimalPostProcessingRequested(int displayId) { return false; }
    @Override public boolean shouldAlwaysRespectAppRequestedMode() { return false; }
    @Override public boolean areUserDisabledHdrTypesAllowed() { return true; }
    @Override public int[] getUserDisabledHdrTypes() { return new int[0]; }
    @Override public int[] getSupportedHdrOutputTypes() { return new int[0]; }
    @Override public float getHighestHdrSdrRatio(int displayId) { return 1f; }
    @Override public boolean requestDisplayPower(int displayId, int state) { return true; }

    // --- step53: HDR は無い画面なので、変換はせずそのまま流す（PASSTHROUGH）
    @Override public android.hardware.display.HdrConversionMode getHdrConversionMode() {
        return new android.hardware.display.HdrConversionMode(android.hardware.display.HdrConversionMode.HDR_CONVERSION_PASSTHROUGH);
    }
    @Override public android.hardware.display.HdrConversionMode getHdrConversionModeSetting() { return getHdrConversionMode(); }

    // --- step53: 仮の画面（画面の録画・別の画面への映し出し用）は作れないので -1（DisplayManager はアプリに null を返す）
    @Override public int createVirtualDisplay(android.hardware.display.VirtualDisplayConfig c, android.hardware.display.IVirtualDisplayCallback cb, android.media.projection.IMediaProjection p, String pkg) {
        Sys.log("仮の画面は作れません: " + pkg);
        return -1;
    }

    // --- step56j: Wi-Fi で映す画面（Miracast）は無い。本物で「その機能が無い」時と同じ形の答え（null だと MediaRouter が落ちる）
    @Override public android.hardware.display.WifiDisplayStatus getWifiDisplayStatus() { return new android.hardware.display.WifiDisplayStatus(); }
    // --- step56k
    // 明るさを単位つきで: 0 = 0〜1 の数、1 = 百分率（本物の DisplayManager.BRIGHTNESS_UNIT_*）
    @Override public float getBrightnessByUnit(int displayId, int unit) {
        float b = getBrightness(displayId);
        if (unit == 0) return b;
        if (unit == 1) return b * 100f;
        throw new IllegalArgumentException("Invalid brightness unit: " + unit);
    }
    // 一番暗い明るさの曲線: 本物の既定の設定は空
    @Override public android.hardware.display.Curve getMinimumBrightnessCurve() { return new android.hardware.display.Curve(new float[0], new float[0]); }
}
