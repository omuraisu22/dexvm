package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（WindowManagerService$Session）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class WindowManagerServiceSessionDefaults extends android.view.IWindowSession.Stub {
    protected WindowManagerServiceSessionDefaults() { super(); }
    @Override public void cancelDragAndDrop(android.os.IBinder p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public boolean cancelDraw(android.view.IWindow p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public void clearTouchableRegion(android.view.IWindow p0) { /* 本物と同じ答え */ }
    @Override public void dragRecipientEntered(android.view.IWindow p0) { /* 本物と同じ答え */ }
    @Override public void dragRecipientExited(android.view.IWindow p0) { /* 本物と同じ答え */ }
    @Override public boolean dropForAccessibility(android.view.IWindow p0, int p1, int p2) { /* 本物と同じ答え */ return false; }
    @Override public void finishMovingTask(android.view.IWindow p0) { /* 本物と同じ答え */ }
    @Override public void grantEmbeddedWindowFocus(android.view.IWindow p0, android.window.InputTransferToken p1, boolean p2) { /* 本物と同じ答え */ }
    @Override public android.view.InputChannel grantInputChannel(android.view.WindowInputChannelParams p0) { DefHit.nofeat("WindowManagerServiceSession.grantInputChannel", "ほかのアプリの画面の埋め込み（SurfaceControlViewHost）"); return null; }
    @Override public boolean moveFocusToAdjacentWindow(android.view.IWindow p0, int p1) { /* 本物と同じ答え */ return false; }
    @Override public void notifyImeWindowVisibilityChangedFromClient(android.view.IWindow p0, boolean p1, android.view.inputmethod.ImeTracker.Token p2) { /* 本物と同じ答え */ }
    @Override public boolean outOfMemory(android.view.IWindow p0) { /* 本物と同じ答え */ return false; }
    @Override public android.os.IBinder performDrag(android.view.IWindow p0, int p1, android.view.SurfaceControl p2, int p3, int p4, int p5, float p6, float p7, float p8, float p9, android.content.ClipData p10) { DefHit.nofeat("WindowManagerServiceSession.performDrag", "ドラッグ＆ドロップ（View.startDragAndDrop は false になります）"); return null; }
    @Override public void reportDecorViewGestureInterceptionChanged(android.view.IWindow p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void reportDropResult(android.view.IWindow p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void reportKeepClearAreasChanged(android.view.IWindow p0, java.util.List<android.graphics.Rect> p1, java.util.List<android.graphics.Rect> p2) { /* 本物と同じ答え */ }
    @Override public void sendWallpaperCommand(android.os.IBinder p0, java.lang.String p1, int p2, int p3, int p4, android.os.Bundle p5) { /* 本物と同じ答え */ }
    @Override public void setOnBackInvokedCallbackInfoToEmbedded(android.window.InputTransferToken p0, android.window.OnBackInvokedCallbackInfo p1) { /* 本物と同じ答え */ }
    @Override public void setShouldZoomOutWallpaper(android.os.IBinder p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void setWallpaperDisplayOffset(android.os.IBinder p0, int p1, int p2) { /* 本物と同じ答え */ }
    @Override public void setWallpaperPosition(android.os.IBinder p0, float p1, float p2, float p3, float p4) { /* 本物と同じ答え */ }
    @Override public boolean startMovingTask(android.view.IWindow p0, float p1, float p2) { /* 本物と同じ答え */ return false; }
    @Override public void updateAnimatingTypes(android.view.IWindow p0, int p1, android.view.inputmethod.ImeTracker.Token p2) { /* 本物と同じ答え */ }
    @Override public void updateInputChannel(android.view.WindowInputChannelParams p0) { /* 本物と同じ答え */ }
    @Override public void updateTapExcludeRegion(android.view.IWindow p0, android.graphics.Region p1) { /* 本物と同じ答え */ }
}
