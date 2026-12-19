package dexvm.sys.webview;

// tools/genwv.py が作ります（手で直さない）
@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})
public class ProviderBase implements android.webkit.WebViewProvider, android.webkit.WebViewProvider.ViewDelegate, android.webkit.WebViewProvider.ScrollDelegate {
    @Override public void addJavascriptInterface(java.lang.Object p0, java.lang.String p1) {  }
    @Override public boolean canGoBack() { return false; }
    @Override public boolean canGoBackOrForward(int p0) { return false; }
    @Override public boolean canGoForward() { return false; }
    @Override public boolean canZoomIn() { return false; }
    @Override public boolean canZoomOut() { return false; }
    @Override public android.graphics.Picture capturePicture() { return null; }
    @Override public void clearCache(boolean p0) {  }
    @Override public void clearFormData() {  }
    @Override public void clearHistory() {  }
    @Override public void clearMatches() {  }
    @Override public void clearSslPreferences() {  }
    @Override public void clearView() {  }
    @Override public android.webkit.WebBackForwardList copyBackForwardList() { return null; }
    @Override public android.print.PrintDocumentAdapter createPrintDocumentAdapter(java.lang.String p0) { return null; }
    @Override public android.webkit.WebMessagePort[] createWebMessageChannel() { return null; }
    @Override public void destroy() {  }
    @Override public void documentHasImages(android.os.Message p0) {  }
    @Override public void dumpViewHierarchyWithProperties(java.io.BufferedWriter p0, int p1) {  }
    @Override public void evaluateJavaScript(java.lang.String p0, android.webkit.ValueCallback<java.lang.String> p1) {  }
    @Override public int findAll(java.lang.String p0) { return 0; }
    @Override public void findAllAsync(java.lang.String p0) {  }
    @Override public android.view.View findHierarchyView(java.lang.String p0, int p1) { return null; }
    @Override public void findNext(boolean p0) {  }
    @Override public void flingScroll(int p0, int p1) {  }
    @Override public void freeMemory() {  }
    @Override public android.net.http.SslCertificate getCertificate() { return null; }
    @Override public int getContentHeight() { return 0; }
    @Override public int getContentWidth() { return 0; }
    @Override public android.graphics.Bitmap getFavicon() { return null; }
    @Override public android.webkit.WebView.HitTestResult getHitTestResult() { return null; }
    @Override public java.lang.String[] getHttpAuthUsernamePassword(java.lang.String p0, java.lang.String p1) { return null; }
    @Override public java.lang.String getOriginalUrl() { return null; }
    @Override public int getProgress() { return 0; }
    @Override public boolean getRendererPriorityWaivedWhenNotVisible() { return false; }
    @Override public int getRendererRequestedPriority() { return 0; }
    @Override public float getScale() { return 0; }
    @Override public android.webkit.WebViewProvider.ScrollDelegate getScrollDelegate() { return null; }
    @Override public android.webkit.WebSettings getSettings() { return null; }
    @Override public java.lang.String getTitle() { return null; }
    @Override public java.lang.String getTouchIconUrl() { return null; }
    @Override public java.lang.String getUrl() { return null; }
    @Override public android.webkit.WebViewProvider.ViewDelegate getViewDelegate() { return null; }
    @Override public int getVisibleTitleHeight() { return 0; }
    @Override public android.webkit.WebChromeClient getWebChromeClient() { return null; }
    @Override public android.webkit.WebViewClient getWebViewClient() { return null; }
    @Override public android.webkit.WebViewRenderProcess getWebViewRenderProcess() { return null; }
    @Override public android.webkit.WebViewRenderProcessClient getWebViewRenderProcessClient() { return null; }
    @Override public android.view.View getZoomControls() { return null; }
    @Override public void goBack() {  }
    @Override public void goBackOrForward(int p0) {  }
    @Override public void goForward() {  }
    @Override public void init(java.util.Map<java.lang.String, java.lang.Object> p0, boolean p1) {  }
    @Override public void insertVisualStateCallback(long p0, android.webkit.WebView.VisualStateCallback p1) {  }
    @Override public void invokeZoomPicker() {  }
    @Override public boolean isPaused() { return false; }
    @Override public boolean isPrivateBrowsingEnabled() { return false; }
    @Override public void loadData(java.lang.String p0, java.lang.String p1, java.lang.String p2) {  }
    @Override public void loadDataWithBaseURL(java.lang.String p0, java.lang.String p1, java.lang.String p2, java.lang.String p3, java.lang.String p4) {  }
    @Override public void loadUrl(java.lang.String p0) {  }
    @Override public void loadUrl(java.lang.String p0, java.util.Map<java.lang.String, java.lang.String> p1) {  }
    @Override public void notifyFindDialogDismissed() {  }
    @Override public void onPause() {  }
    @Override public void onResume() {  }
    @Override public boolean overlayHorizontalScrollbar() { return false; }
    @Override public boolean overlayVerticalScrollbar() { return false; }
    @Override public boolean pageDown(boolean p0) { return false; }
    @Override public boolean pageUp(boolean p0) { return false; }
    @Override public void pauseTimers() {  }
    @Override public void postMessageToMainFrame(android.webkit.WebMessage p0, android.net.Uri p1) {  }
    @Override public void postUrl(java.lang.String p0, byte[] p1) {  }
    @Override public void reload() {  }
    @Override public void removeJavascriptInterface(java.lang.String p0) {  }
    @Override public void requestFocusNodeHref(android.os.Message p0) {  }
    @Override public void requestImageRef(android.os.Message p0) {  }
    @Override public boolean restorePicture(android.os.Bundle p0, java.io.File p1) { return false; }
    @Override public android.webkit.WebBackForwardList restoreState(android.os.Bundle p0) { return null; }
    @Override public void resumeTimers() {  }
    @Override public void savePassword(java.lang.String p0, java.lang.String p1, java.lang.String p2) {  }
    @Override public boolean savePicture(android.os.Bundle p0, java.io.File p1) { return false; }
    @Override public android.webkit.WebBackForwardList saveState(android.os.Bundle p0) { return null; }
    @Override public void saveWebArchive(java.lang.String p0) {  }
    @Override public void saveWebArchive(java.lang.String p0, boolean p1, android.webkit.ValueCallback<java.lang.String> p2) {  }
    @Override public void setCertificate(android.net.http.SslCertificate p0) {  }
    @Override public void setDownloadListener(android.webkit.DownloadListener p0) {  }
    @Override public void setFindListener(android.webkit.WebView.FindListener p0) {  }
    @Override public void setHorizontalScrollbarOverlay(boolean p0) {  }
    @Override public void setHttpAuthUsernamePassword(java.lang.String p0, java.lang.String p1, java.lang.String p2, java.lang.String p3) {  }
    @Override public void setInitialScale(int p0) {  }
    @Override public void setMapTrackballToArrowKeys(boolean p0) {  }
    @Override public void setNetworkAvailable(boolean p0) {  }
    @Override public void setPictureListener(android.webkit.WebView.PictureListener p0) {  }
    @Override public void setRendererPriorityPolicy(int p0, boolean p1) {  }
    @Override public void setVerticalScrollbarOverlay(boolean p0) {  }
    @Override public void setWebChromeClient(android.webkit.WebChromeClient p0) {  }
    @Override public void setWebViewClient(android.webkit.WebViewClient p0) {  }
    @Override public void setWebViewRenderProcessClient(java.util.concurrent.Executor p0, android.webkit.WebViewRenderProcessClient p1) {  }
    @Override public boolean showFindDialog(java.lang.String p0, boolean p1) { return false; }
    @Override public void stopLoading() {  }
    @Override public boolean zoomBy(float p0) { return false; }
    @Override public boolean zoomIn() { return false; }
    @Override public boolean zoomOut() { return false; }
    @Override public boolean dispatchKeyEvent(android.view.KeyEvent p0) { return false; }
    @Override public android.view.View findFocus(android.view.View p0) { return null; }
    @Override public android.view.accessibility.AccessibilityNodeProvider getAccessibilityNodeProvider() { return null; }
    @Override public android.os.Handler getHandler(android.os.Handler p0) { return null; }
    @Override public void onActivityResult(int p0, int p1, android.content.Intent p2) {  }
    @Override public void onAttachedToWindow() {  }
    @Override public void onConfigurationChanged(android.content.res.Configuration p0) {  }
    @Override public android.view.inputmethod.InputConnection onCreateInputConnection(android.view.inputmethod.EditorInfo p0) { return null; }
    @Override public void onDetachedFromWindow() {  }
    @Override public boolean onDragEvent(android.view.DragEvent p0) { return false; }
    @Override public void onDraw(android.graphics.Canvas p0) {  }
    @Override public void onDrawVerticalScrollBar(android.graphics.Canvas p0, android.graphics.drawable.Drawable p1, int p2, int p3, int p4, int p5) {  }
    @Override public void onFinishTemporaryDetach() {  }
    @Override public void onFocusChanged(boolean p0, int p1, android.graphics.Rect p2) {  }
    @Override public boolean onGenericMotionEvent(android.view.MotionEvent p0) { return false; }
    @Override public boolean onHoverEvent(android.view.MotionEvent p0) { return false; }
    @Override public void onInitializeAccessibilityEvent(android.view.accessibility.AccessibilityEvent p0) {  }
    @Override public void onInitializeAccessibilityNodeInfo(android.view.accessibility.AccessibilityNodeInfo p0) {  }
    @Override public boolean onKeyDown(int p0, android.view.KeyEvent p1) { return false; }
    @Override public boolean onKeyMultiple(int p0, int p1, android.view.KeyEvent p2) { return false; }
    @Override public boolean onKeyUp(int p0, android.view.KeyEvent p1) { return false; }
    @Override public void onMeasure(int p0, int p1) {  }
    @Override public void onOverScrolled(int p0, int p1, boolean p2, boolean p3) {  }
    @Override public void onProvideVirtualStructure(android.view.ViewStructure p0) {  }
    @Override public void onScrollChanged(int p0, int p1, int p2, int p3) {  }
    @Override public void onSizeChanged(int p0, int p1, int p2, int p3) {  }
    @Override public void onStartTemporaryDetach() {  }
    @Override public boolean onTouchEvent(android.view.MotionEvent p0) { return false; }
    @Override public boolean onTrackballEvent(android.view.MotionEvent p0) { return false; }
    @Override public void onVisibilityChanged(android.view.View p0, int p1) {  }
    @Override public void onWindowFocusChanged(boolean p0) {  }
    @Override public void onWindowVisibilityChanged(int p0) {  }
    @Override public boolean performAccessibilityAction(int p0, android.os.Bundle p1) { return false; }
    @Override public boolean performLongClick() { return false; }
    @Override public void preDispatchDraw(android.graphics.Canvas p0) {  }
    @Override public boolean requestChildRectangleOnScreen(android.view.View p0, android.graphics.Rect p1, boolean p2) { return false; }
    @Override public boolean requestFocus(int p0, android.graphics.Rect p1) { return false; }
    @Override public void setBackgroundColor(int p0) {  }
    @Override public boolean setFrame(int p0, int p1, int p2, int p3) { return false; }
    @Override public void setLayerType(int p0, android.graphics.Paint p1) {  }
    @Override public void setLayoutParams(android.view.ViewGroup.LayoutParams p0) {  }
    @Override public void setOverScrollMode(int p0) {  }
    @Override public void setScrollBarStyle(int p0) {  }
    @Override public boolean shouldDelayChildPressedState() { return false; }
    @Override public int computeHorizontalScrollOffset() { return 0; }
    @Override public int computeHorizontalScrollRange() { return 0; }
    @Override public void computeScroll() {  }
    @Override public int computeVerticalScrollExtent() { return 0; }
    @Override public int computeVerticalScrollOffset() { return 0; }
    @Override public int computeVerticalScrollRange() { return 0; }
}
