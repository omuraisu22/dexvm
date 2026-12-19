package dexvm.sys;

import android.graphics.Point;
import android.graphics.Rect;
import android.os.IBinder;
import android.util.MergedConfiguration;
import android.view.DisplayInfo;
import android.view.IWindow;
import android.view.IWindowManager;
import android.view.IWindowSession;
import android.view.IWindowSessionCallback;
import android.view.InputChannel;
import android.view.InsetsState;
import android.view.SurfaceControl;
import android.view.WindowManager;
import android.view.WindowManagerGlobal;
import android.view.WindowRelayoutResult;
import java.util.HashMap;

/**
 * 本物の WindowManagerService の代わり。画面は 1 枚、窓はどれも画面いっぱい（システムの帯は無し）。
 * 窓を描く先（Surface）は WindowSession.relayout で渡す。
 */
public abstract class WindowManagerService extends WindowManagerServiceDefaults {
    // DexVM には画面ロックが無いので、「ロックを外して」には、すぐ「外れた」と答える（本物も鍵が無ければそう答える）
    @Override public void exitKeyguardSecurely(android.view.IOnKeyguardExitResult cb) { if (cb != null) try { cb.onKeyguardExitResult(true); } catch (android.os.RemoteException e) {} }
    static final float[] SCALES = { 1f, 1f, 1f };

    @Override public IWindowSession openSession(IWindowSessionCallback cb) { return (IWindowSession) Sys.make("dexvm.sys.WindowManagerService$Session"); }
    @Override public boolean hasNavigationBar(int displayId) { return false; }
    @Override public float getCurrentAnimatorScale() { return SCALES[2]; }
    @Override public float getAnimationScale(int which) { return SCALES[which]; }
    @Override public float[] getAnimationScales() { return SCALES.clone(); }
    @Override public boolean isKeyguardLocked() { return false; }
    @Override public boolean isKeyguardSecure(int userId) { return false; }
    @Override public boolean isInTouchMode(int displayId) { return true; }
    @Override public void setInTouchMode(boolean inTouch, int displayId) {}
    @Override public void setInTouchModeOnAllDisplays(boolean inTouch) {}
    @Override public int getDefaultDisplayRotation() { return 0; }
    @Override public int getDisplayUserRotation(int displayId) { return 0; }
    @Override public int watchRotation(android.view.IRotationWatcher w, int displayId) { return 0; }
    @Override public void getInitialDisplaySize(int displayId, Point size) { DisplayInfo d = DisplayManagerService.info(); size.set(d.logicalWidth, d.logicalHeight); }
    @Override public void getBaseDisplaySize(int displayId, Point size) { getInitialDisplaySize(displayId, size); }
    @Override public void getWindowInsets(int displayId, IBinder token, InsetsState out) { out.set(insets(), true); }

    static Rect screen() { DisplayInfo d = DisplayManagerService.info(); return new Rect(0, 0, d.logicalWidth, d.logicalHeight); }
    static InsetsState insets() {
        InsetsState s = new InsetsState();
        Rect r = screen();
        s.setDisplayFrame(r);
        s.setDisplayShape(android.view.DisplayShape.NONE);
        // キーボード（本物は IME の窓。ImeInsetsSourceProvider がその大きさを ID_IME の source にする）
        if (imeHeight > 0) {
            s.getOrCreateSource(android.view.InsetsSource.ID_IME, android.view.WindowInsets.Type.ime())
                    .setFrame(r.left, r.bottom - Math.min(imeHeight, r.height()), r.right, r.bottom).setVisible(true);
        }
        return s;
    }
    static void fill(WindowRelayoutResult out, int w, int h) {
        Rect r = screen();
        if (w > 0 && h > 0) r.set(0, 0, Math.min(w, r.width()), Math.min(h, r.height()));
        out.frames.frame.set(r);
        out.frames.displayFrame.set(screen());
        out.frames.parentFrame.set(screen());
        out.frames.compatScale = 1f;
        android.content.res.Configuration c = Apps.configuration();
        c.windowConfiguration.setBounds(screen());
        c.windowConfiguration.setAppBounds(screen());
        c.windowConfiguration.setMaxBounds(screen());
        c.windowConfiguration.setWindowingMode(android.app.WindowConfiguration.WINDOWING_MODE_FULLSCREEN);
        c.windowConfiguration.setActivityType(android.app.WindowConfiguration.ACTIVITY_TYPE_STANDARD);
        out.mergedConfiguration.setConfiguration(c, c);
        out.insetsState.set(insets(), true);
    }

    /** 1 つの窓（本物の WindowState） */
    static final class Win {
        final WindowManager.LayoutParams attrs = new WindowManager.LayoutParams();
        InputChannel server;
        IWindow client;
        SurfaceControl sc, dim;
        int z;
        boolean shown;
        boolean imeWanted;   // この窓の requestedVisibleTypes に ime() がある
        final Rect frame = new Rect();
        // View.getWindowId で渡す印と、その「的になった・外れた」を聞く人（本物の WindowState.mWindowId）
        android.view.IWindowId id;
        final java.util.ArrayList<android.view.IWindowFocusObserver> focusObs = new java.util.ArrayList<>();
    }
    /** 全部の窓（入力の的を決める時に見る） */
    static final java.util.ArrayList<Win> ALL = new java.util.ArrayList<>();
    static Win focus;
    /** ページのキーボードがふさいでいる高さ（px。0 = 出ていない） */
    static int imeHeight;

    /** キーボードの高さが変わった: 全部の窓に新しい InsetsState を送る（本物の InsetsStateController.notifyInsetsChanged → IWindow.insetsControlChanged） */
    static void setImeHeight(int h) {
        if (h < 0) h = 0;
        if (h == imeHeight) return;
        imeHeight = h;
        Sys.log("キーボードの高さ: " + h);
        for (Win w : new java.util.ArrayList<>(ALL)) {
            if (w.client == null) continue;
            try { w.client.insetsControlChanged(insets(), new android.view.InsetsSourceControl.Array()); }
            catch (Throwable t) { Sys.log("insetsControlChanged: " + t); }
        }
    }

    /** 入力の的: 見えていて的になれる（FLAG_NOT_FOCUSABLE でない）窓の一番上（本物の DisplayContent.findFocusedWindow） */
    static void updateFocus() {
        Win best = null;
        for (Win w : ALL) {
            if (!w.shown || w.server == null || (w.attrs.flags & WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE) != 0) continue;
            if (best == null || w.z > best.z) best = w;
        }
        if (best == focus) return;
        Win old = focus;
        focus = best;
        if (old != null) for (android.view.IWindowFocusObserver o : new java.util.ArrayList<>(old.focusObs)) { try { o.focusLost(old.client.asBinder()); } catch (Throwable e) {} }
        if (best != null && best.client != null) for (android.view.IWindowFocusObserver o : new java.util.ArrayList<>(best.focusObs)) { try { o.focusGained(best.client.asBinder()); } catch (Throwable e) {} }
        Ime.setWanted(best != null && best.imeWanted);   // キーボードは的の窓の願いどおり（本物の ImeInsetsSourceProvider）
        SurfaceControl.Transaction t = new SurfaceControl.Transaction();
        if (best != null) t.setFocusedWindow(best.server.getToken(), String.valueOf(best.attrs.getTitle()), 0);
        else t.removeCurrentInputFocus(0);
        t.apply();
    }
    static int nextZ = 2;
    /** 重なりの順（本物の WindowToken・DisplayArea の順を簡単にしたもの）:
     *  Activity ごとに一段。その中で本体の窓（TYPE_BASE_APPLICATION）が一番下、ダイアログなどはその上。
     *  子の窓（パネル・ポップアップ）は親のすぐ上。システムの窓（トーストなど）はアプリの全部より上。 */
    static int nextAppBase = 10, nextSys = 1000000;
    static final HashMap<IBinder, int[]> GROUPS = new HashMap<>();
    static int zFor(WindowManager.LayoutParams a) {
        int t = a.type;
        if (t >= WindowManager.LayoutParams.FIRST_APPLICATION_WINDOW && t <= WindowManager.LayoutParams.LAST_APPLICATION_WINDOW) {
            int[] g = a.token == null ? null : GROUPS.get(a.token);
            if (g == null) { g = new int[] { nextAppBase, 0 }; nextAppBase += 20; if (a.token != null) GROUPS.put(a.token, g); }
            if (t == WindowManager.LayoutParams.TYPE_BASE_APPLICATION) return g[0];
            if (t == WindowManager.LayoutParams.TYPE_APPLICATION_STARTING) return g[0] + 18;
            g[1] = Math.min(7, g[1] + 1);
            return g[0] + 2 * g[1];
        }
        if (t >= WindowManager.LayoutParams.FIRST_SUB_WINDOW && t <= WindowManager.LayoutParams.LAST_SUB_WINDOW) {
            for (Win p : ALL) if (p.client != null && a.token != null && p.client.asBinder() == a.token) return p.z + 1;
        }
        nextSys += 2;
        return nextSys;
    }
    static final android.view.WindowLayout LAYOUT = new android.view.WindowLayout();

    /** 窓の場所を決める（本物の WindowLayout.computeFrames。ダイアログは真ん中など） */
    static void layout(Win w, int rw, int rh, WindowRelayoutResult out) {
        fill(out, -1, -1);
        Rect s = screen();
        LAYOUT.computeFrames(w.attrs, insets(), s, s, android.app.WindowConfiguration.WINDOWING_MODE_FULLSCREEN, rw, rh,
                android.view.WindowInsets.Type.defaultVisible(), 1f, out.frames);
        w.frame.set(out.frames.frame);
    }

    /** 層の場所・重なり・入力の範囲・後ろを暗くする層を SurfaceFlinger に渡す（本物の WindowState.prepareSurfaces と Dimmer） */
    static void place(Win w, boolean visible) {
        if (w.sc == null) return;
        w.shown = visible;
        SurfaceControl.Transaction t = new SurfaceControl.Transaction();
        if (visible) {
            t.setPosition(w.sc, w.frame.left - w.attrs.surfaceInsets.left, w.frame.top - w.attrs.surfaceInsets.top).setLayer(w.sc, w.z).show(w.sc);
            android.view.InputWindowHandle h = new android.view.InputWindowHandle(null, 0);
            h.token = w.server != null ? w.server.getToken() : null;
            h.name = String.valueOf(w.attrs.getTitle());
            h.layoutParamsFlags = w.attrs.flags;
            h.layoutParamsType = w.attrs.type;
            h.frame.set(w.frame);
            h.touchableRegion.set(w.frame);
            h.surfaceInset = w.attrs.surfaceInsets.left;
            t.setInputWindowInfo(w.sc, h);
        } else {
            t.hide(w.sc);
        }
        boolean dim = visible && (w.attrs.flags & WindowManager.LayoutParams.FLAG_DIM_BEHIND) != 0;
        if (dim) {
            if (w.dim == null) w.dim = new SurfaceControl.Builder().setName("Dim Layer").setColorLayer().setCallsite("dexvm.dim").build();
            t.setColor(w.dim, new float[] { 0, 0, 0 }).setAlpha(w.dim, w.attrs.dimAmount).setLayer(w.dim, w.z - 1).show(w.dim);
        } else if (w.dim != null) {
            t.hide(w.dim);
        }
        t.apply();
        updateFocus();
    }

    /** IWindowSession: アプリの 1 つの窓の出し入れ・大きさ決め（ViewRootImpl が呼ぶ） */
    public abstract static class Session extends WindowManagerServiceSessionDefaults {
        // --- step56k: 壁紙の寄り具合（0〜1 の外は本物も IllegalArgumentException）。壁紙は描いていないので覚えるだけ
        @Override public void setWallpaperZoomOut(android.os.IBinder window, float zoom) {
            if (Float.compare(0f, zoom) > 0 || Float.compare(1f, zoom) < 0) throw new IllegalArgumentException("Zoom must be a valid float between 0 and 1: " + zoom);
        }
        @Override public void reportSystemGestureExclusionChanged(android.view.IWindow window, java.util.List<android.graphics.Rect> exclusionRects) {}
        final HashMap<IBinder, Win> windows = new HashMap<>();
        // step56j: 画面の一部の「印（ハッシュ）」作り。DexVM は印の作り方を 1 つも持たない（getSupportedDisplayHashAlgorithms が空）ので、
        // 本物と同じ「その作り方は無い」の答えを返す（答えが無いと、アプリの受け手はずっと待つ）
        @Override public void generateDisplayHash(android.view.IWindow window, android.graphics.Rect bounds, String algo, android.os.RemoteCallback cb) {
            if (cb == null) return;
            android.os.Bundle b = new android.os.Bundle();
            b.putInt(android.view.displayhash.DisplayHashResultCallback.EXTRA_DISPLAY_HASH_ERROR_CODE,
                    android.view.displayhash.DisplayHashResultCallback.DISPLAY_HASH_ERROR_INVALID_HASH_ALGORITHM);
            cb.sendResult(b);
        }
        @Override public android.view.IWindowId getWindowId(IBinder token) {
            final Win w = windows.get(token);
            if (w == null) return null;
            if (w.id == null) w.id = new android.view.IWindowId.Stub() {
                @Override public boolean isFocused() { return focus == w; }
                @Override public void registerFocusObserver(android.view.IWindowFocusObserver o) { if (o != null) w.focusObs.add(o); }
                @Override public void unregisterFocusObserver(android.view.IWindowFocusObserver o) {
                    for (int i = w.focusObs.size() - 1; i >= 0; i--) if (o != null && w.focusObs.get(i).asBinder() == o.asBinder()) w.focusObs.remove(i);
                }
            };
            return w.id;
        }

        @Override public int addToDisplayAsUser(IWindow window, WindowManager.LayoutParams attrs, int viewVisibility, int displayId,
                int userId, int requestedVisibleTypes, InputChannel outInputChannel, WindowRelayoutResult out) {
            Win w = new Win();
            w.attrs.copyFrom(attrs);
            w.client = window;
            w.z = zFor(w.attrs);
            windows.put(window.asBinder(), w);
            ALL.add(w);
            Sys.log("窓を足した: " + attrs.getTitle() + " type=" + attrs.type);
            // 入力の口（本物の WindowState.openInputChannel: 片方は InputDispatcher、片方はアプリへ）
            if (outInputChannel != null) {
                InputChannel[] pair = InputChannel.openInputChannelPair(String.valueOf(attrs.getTitle()));
                w.server = pair[0];
                pair[1].copyTo(outInputChannel);
            }
            layout(w, -1, -1, out);
            return WindowManagerGlobal.ADD_OKAY | WindowManagerGlobal.ADD_FLAG_APP_VISIBLE | WindowManagerGlobal.ADD_FLAG_IN_TOUCH_MODE;
        }
        @Override public int addToDisplay(IWindow window, WindowManager.LayoutParams attrs, int viewVisibility, int displayId,
                int requestedVisibleTypes, InputChannel outInputChannel, WindowRelayoutResult out) {
            return addToDisplayAsUser(window, attrs, viewVisibility, displayId, 0, requestedVisibleTypes, outInputChannel, out);
        }

        void giveSurface(Win w, int viewVisibility, SurfaceControl outSurface) {
            if (outSurface == null) return;
            if (viewVisibility != android.view.View.VISIBLE) { outSurface.release(); place(w, false); return; }
            if (w.sc == null) {
                w.sc = new SurfaceControl.Builder().setName(String.valueOf(w.attrs.getTitle())).setBufferSize(w.frame.width(), w.frame.height())
                        .setFormat(android.graphics.PixelFormat.TRANSLUCENT).setCallsite("dexvm.relayout").build();
            }
            outSurface.copyFrom(w.sc, "dexvm.relayout");
            place(w, true);
        }
        @Override public int relayout(IWindow window, WindowManager.LayoutParams attrs, int requestedWidth, int requestedHeight,
                int viewVisibility, int flags, int seq, int lastSyncSeqId, WindowRelayoutResult out, SurfaceControl outSurface) {
            Win w = windows.get(window.asBinder());
            if (w == null) { fill(out, -1, -1); return 0; }
            if (attrs != null) w.attrs.copyFrom(attrs);
            layout(w, requestedWidth, requestedHeight, out);
            giveSurface(w, viewVisibility, outSurface);
            Sys.log("relayout: " + requestedWidth + "x" + requestedHeight + " visible=" + viewVisibility + " frame=" + w.frame.toShortString());
            return 0;
        }
        @Override public int relayout2(IWindow window, WindowManager.LayoutParams attrs, int requestedWidth, int requestedHeight,
                int viewVisibility, int flags, int seq, int lastSyncSeqId, SurfaceControl outSurface, WindowRelayoutResult out) {
            return relayout(window, attrs, requestedWidth, requestedHeight, viewVisibility, flags, seq, lastSyncSeqId, out, outSurface);
        }
        /** 大きさが変わらない時の relayout（返事は無い。層だけ渡す） */
        @Override public void relayoutAsync2(IWindow window, WindowManager.LayoutParams attrs, int requestedWidth, int requestedHeight,
                int viewVisibility, int flags, int seq, int lastSyncSeqId, SurfaceControl outSurface) {
            Win w = windows.get(window.asBinder());
            if (w == null) return;
            if (attrs != null) w.attrs.copyFrom(attrs);
            giveSurface(w, viewVisibility, outSurface);
        }
        @Override public void relayoutAsync(IWindow window, WindowManager.LayoutParams attrs, int requestedWidth, int requestedHeight,
                int viewVisibility, int flags, int seq, int lastSyncSeqId) {
            Win w = windows.get(window.asBinder());
            if (w != null && attrs != null) w.attrs.copyFrom(attrs);
        }
        /** 窓が見せたい帯（ime() があればキーボードを出す。本物は InsetsControlTarget から ImeVisibility を決める） */
        @Override public void updateRequestedVisibleTypes(IWindow window, int types, android.view.inputmethod.ImeTracker.Token token) {
            Win w = windows.get(window.asBinder());
            if (w == null) return;
            w.imeWanted = (types & android.view.WindowInsets.Type.ime()) != 0;
            if (w == focus) Ime.setWanted(w.imeWanted);
        }
        @Override public void setOnBackInvokedCallbackInfo(IWindow window, android.window.OnBackInvokedCallbackInfo info) { }
        @Override public void remove(IBinder window) {
            Win w = windows.remove(window);
            if (w == null) return;
            place(w, false);
            ALL.remove(w);
            updateFocus();
            if (w.server != null) w.server.dispose();
            // 本物の WindowSurfaceController.destroy と同じく、係が持っていた層を手放す（アプリ側も手放すと画面から消える）
            if (w.sc != null) { w.sc.release(); w.sc = null; }
            if (w.dim != null) { w.dim.release(); w.dim = null; }
            Sys.log("窓を消した: " + w.attrs.getTitle());
        }
        @Override public void finishDrawing(IWindow window, SurfaceControl.Transaction t, int seqId) { Sys.log("finishDrawing"); }
        @Override public void pokeDrawLock(IBinder window) {}
        @Override public void setInsets(IWindow window, int touchableInsets, Rect contentInsets, Rect visibleInsets, android.graphics.Region touchableRegion) {}
        @Override public void onRectangleOnScreenRequested(IBinder token, Rect rectangle, int source) {}
    }

    // --- step50 ---
    private static int dpi() { return android.content.res.Resources.getSystem().getDisplayMetrics().densityDpi; }
    @Override public int getInitialDisplayDensity(int displayId) { return dpi(); }
    @Override public int getBaseDisplayDensity(int displayId) { return dpi(); }
    @Override public int getWindowingMode(int displayId) { return 1; }               // WINDOWING_MODE_FULLSCREEN
    @Override public int getImeDisplayId() { return 0; }
    @Override public int getPreferredOptionsPanelGravity(int displayId) { return android.view.Gravity.CENTER_HORIZONTAL | android.view.Gravity.BOTTOM; }
    @Override public int getDockedStackSide() { return -1; }
    @Override public boolean shouldShowSystemDecors(int displayId) { return displayId == 0; }
    @Override public int getLetterboxBackgroundColorInArgb() { return 0xff000000; }
    @Override public boolean isSafeModeEnabled() { return false; }
    @Override public boolean isRotationFrozen() { return false; }
    @Override public boolean isDisplayRotationFrozen(int displayId) { return false; }
    @Override public int[] registerDisplayWindowListener(android.view.IDisplayWindowListener listener) { return new int[] { 0 }; }

    // --- step53: 聞かれたらすぐ今の様子を返す。この画面にはロック画面が無いので、いつも「ロックされていない」
    @Override public void addKeyguardLockedStateListener(com.android.internal.policy.IKeyguardLockedStateListener l) {
        if (l != null) try { l.onKeyguardLockedStateChanged(false); } catch (Exception e) { }
    }
    @Override public void removeKeyguardLockedStateListener(com.android.internal.policy.IKeyguardLockedStateListener l) {}
    // 窓の向こうをぼかす機能は無い（本物でも、性能の低い端末は false）
    @Override public boolean registerCrossWindowBlurEnabledListener(android.view.ICrossWindowBlurEnabledListener l) { return false; }
    @Override public void unregisterCrossWindowBlurEnabledListener(android.view.ICrossWindowBlurEnabledListener l) {}
    // 画面は回らないので、提案される向きはいつも今の向き（0）
    @Override public int registerProposedRotationListener(android.os.IBinder token, android.view.IRotationWatcher w) { return getDefaultDisplayRotation(); }
    // ---------------- step56k ----------------
    // 窓の文脈（WindowContext）を画面につなぐ: 設定と画面の番号を返す。画面は 1 つ
    @Override public android.window.WindowContextInfo attachWindowContextToDisplayArea(android.app.IApplicationThread app, android.os.IBinder token, int type, int displayId, android.os.Bundle options) {
        if (displayId != android.view.Display.DEFAULT_DISPLAY) return null;
        return new android.window.WindowContextInfo(new android.content.res.Configuration(Apps.configuration()), displayId);
    }
    @Override public android.window.WindowContextInfo attachWindowContextToDisplayContent(android.app.IApplicationThread app, android.os.IBinder token, int displayId) {
        return attachWindowContextToDisplayArea(app, token, 0, displayId, null);
    }
    @Override public boolean reparentWindowContextToDisplayArea(android.app.IApplicationThread app, android.os.IBinder token, int displayId) {
        return displayId == android.view.Display.DEFAULT_DISPLAY;
    }
    // キーボードの近道（アプリを開く組み合わせ）: 決めた物は無い
    @Override public android.view.KeyboardShortcutGroup getApplicationLaunchKeyboardShortcuts(int deviceId) {
        return new android.view.KeyboardShortcutGroup("Applications", new java.util.ArrayList<android.view.KeyboardShortcutInfo>());
    }
    @Override public int getDisplayIdByUniqueId(String uniqueId) {
        android.view.DisplayInfo d = DisplayManagerService.info();
        return uniqueId != null && uniqueId.equals(d.uniqueId) ? android.view.Display.DEFAULT_DISPLAY : android.view.Display.INVALID_DISPLAY;
    }
    // 取りうる画面の形: 折りたたみではないので今の形だけ
    @Override public java.util.List<android.view.DisplayInfo> getPossibleDisplayInfo(int displayId) {
        java.util.ArrayList<android.view.DisplayInfo> l = new java.util.ArrayList<>();
        if (displayId == android.view.Display.DEFAULT_DISPLAY) l.add(DisplayManagerService.info());
        return l;
    }
    // 窓が「信頼できる見え方」か: 窓は隠されず全部見えているので、登録されたらすぐ「見えている」と知らせる
    @Override public void registerTrustedPresentationListener(android.os.IBinder window, android.window.ITrustedPresentationListener l,
            android.window.TrustedPresentationThresholds t, int id) {
        if (l != null) try { l.onTrustedPresentationChanged(new int[] { id }, new int[0]); } catch (Exception e) { }
    }
    // 画面の写真: 本物は READ_FRAME_BUFFER が無いと「許可が無い」（SCREEN_CAPTURE_ERROR_MISSING_PERMISSIONS）を知らせる
    @Override public void screenCapture(android.window.ScreenCapture.ScreenCaptureParams p, android.window.IScreenCaptureCallback cb) {
        DefHit.once("screenCapture", "画面の写真（screenCapture）は READ_FRAME_BUFFER が無いので断りました（本物と同じ）");
        if (cb != null) try { cb.onFailure(android.window.ScreenCapture.SCREEN_CAPTURE_ERROR_MISSING_PERMISSIONS); } catch (Exception e) { }
    }
}
