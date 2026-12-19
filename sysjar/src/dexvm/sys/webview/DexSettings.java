package dexvm.sys.webview;

/** WebSettings。ページに伝えるのは UA・JavaScript・拡大の可否・文字の大きさだけ。ほかは覚えておくだけ */
public final class DexSettings extends SettingsBase {
    final DexWebView owner;
    String ua;
    boolean js, dom, zoom = true, builtInZoom, displayZoom = true, wide, overview, loadsImages = true, blockImg, blockNet,
        fileAccess, contentAccess = true, mediaGesture = true, multiWin, jsOpen, saveForm = true, safe = true, offscreen, geo = true, db, appCache;
    int cache = -1, textZoom = 100, mixed = 1, minFont = 8, minLogical = 8, defFont = 16, defFixed = 13, forceDark, algoDark = 0;
    String enc = "UTF-8", std = "sans-serif", fixed = "monospace", sans = "sans-serif", serif = "serif", cursive = "cursive", fantasy = "fantasy";
    android.webkit.WebSettings.LayoutAlgorithm layout = android.webkit.WebSettings.LayoutAlgorithm.NARROW_COLUMNS;

    DexSettings(DexWebView o) { owner = o; }

    void push() {
        owner.send(WV.SET, WV.join("ua", ua == null ? "" : ua, "js", js ? "1" : "0", "zoom", (builtInZoom && zoom) ? "1" : "0",
            "text", String.valueOf(textZoom), "jsopen", jsOpen ? "1" : "0"));
    }

    @Override public String getUserAgentString() { return ua == null ? DexFactory.DexStatics.UA : ua; }
    @Override public void setUserAgentString(String s) { ua = (s == null || s.isEmpty()) ? null : s; push(); }
    @Override public int getUserAgent() { return 0; }
    @Override public void setUserAgent(int u) {}
    @Override public boolean getJavaScriptEnabled() { return js; }
    @Override public void setJavaScriptEnabled(boolean b) { js = b; push(); }
    @Override public boolean getDomStorageEnabled() { return dom; }
    @Override public void setDomStorageEnabled(boolean b) { dom = b; }
    @Override public boolean getDatabaseEnabled() { return db; }
    @Override public void setDatabaseEnabled(boolean b) { db = b; }
    @Override public boolean supportZoom() { return zoom; }
    @Override public void setSupportZoom(boolean b) { zoom = b; push(); }
    @Override public boolean getBuiltInZoomControls() { return builtInZoom; }
    @Override public void setBuiltInZoomControls(boolean b) { builtInZoom = b; push(); }
    @Override public boolean getDisplayZoomControls() { return displayZoom; }
    @Override public void setDisplayZoomControls(boolean b) { displayZoom = b; }
    @Override public boolean getUseWideViewPort() { return wide; }
    @Override public void setUseWideViewPort(boolean b) { wide = b; }
    @Override public boolean getLoadWithOverviewMode() { return overview; }
    @Override public void setLoadWithOverviewMode(boolean b) { overview = b; }
    @Override public boolean getLoadsImagesAutomatically() { return loadsImages; }
    @Override public void setLoadsImagesAutomatically(boolean b) { loadsImages = b; }
    @Override public boolean getBlockNetworkImage() { return blockImg; }
    @Override public void setBlockNetworkImage(boolean b) { blockImg = b; }
    @Override public boolean getBlockNetworkLoads() { return blockNet; }
    @Override public void setBlockNetworkLoads(boolean b) { blockNet = b; }
    @Override public boolean getAllowFileAccess() { return fileAccess; }
    @Override public void setAllowFileAccess(boolean b) { fileAccess = b; }
    @Override public boolean getAllowContentAccess() { return contentAccess; }
    @Override public void setAllowContentAccess(boolean b) { contentAccess = b; }
    @Override public boolean getMediaPlaybackRequiresUserGesture() { return mediaGesture; }
    @Override public void setMediaPlaybackRequiresUserGesture(boolean b) { mediaGesture = b; }
    @Override public boolean supportMultipleWindows() { return multiWin; }
    @Override public void setSupportMultipleWindows(boolean b) { multiWin = b; }
    @Override public boolean getJavaScriptCanOpenWindowsAutomatically() { return jsOpen; }
    @Override public void setJavaScriptCanOpenWindowsAutomatically(boolean b) { jsOpen = b; push(); }
    @Override public int getCacheMode() { return cache; }
    @Override public void setCacheMode(int m) { cache = m; }
    @Override public int getTextZoom() { return textZoom; }
    @Override public void setTextZoom(int z) { textZoom = z; push(); }
    @Override public int getMixedContentMode() { return mixed; }
    @Override public void setMixedContentMode(int m) { mixed = m; }
    @Override public int getMinimumFontSize() { return minFont; }
    @Override public void setMinimumFontSize(int s) { minFont = s; }
    @Override public int getMinimumLogicalFontSize() { return minLogical; }
    @Override public void setMinimumLogicalFontSize(int s) { minLogical = s; }
    @Override public int getDefaultFontSize() { return defFont; }
    @Override public void setDefaultFontSize(int s) { defFont = s; }
    @Override public int getDefaultFixedFontSize() { return defFixed; }
    @Override public void setDefaultFixedFontSize(int s) { defFixed = s; }
    @Override public String getDefaultTextEncodingName() { return enc; }
    @Override public void setDefaultTextEncodingName(String s) { enc = s; }
    @Override public String getStandardFontFamily() { return std; }
    @Override public void setStandardFontFamily(String s) { std = s; }
    @Override public String getFixedFontFamily() { return fixed; }
    @Override public void setFixedFontFamily(String s) { fixed = s; }
    @Override public String getSansSerifFontFamily() { return sans; }
    @Override public void setSansSerifFontFamily(String s) { sans = s; }
    @Override public String getSerifFontFamily() { return serif; }
    @Override public void setSerifFontFamily(String s) { serif = s; }
    @Override public String getCursiveFontFamily() { return cursive; }
    @Override public void setCursiveFontFamily(String s) { cursive = s; }
    @Override public String getFantasyFontFamily() { return fantasy; }
    @Override public void setFantasyFontFamily(String s) { fantasy = s; }
    @Override public android.webkit.WebSettings.LayoutAlgorithm getLayoutAlgorithm() { return layout; }
    @Override public void setLayoutAlgorithm(android.webkit.WebSettings.LayoutAlgorithm l) { layout = l; }
    @Override public boolean getSaveFormData() { return saveForm; }
    @Override public void setSaveFormData(boolean b) { saveForm = b; }
    @Override public boolean getSafeBrowsingEnabled() { return safe; }
    @Override public void setSafeBrowsingEnabled(boolean b) { safe = b; }
    @Override public boolean getOffscreenPreRaster() { return offscreen; }
    @Override public void setOffscreenPreRaster(boolean b) { offscreen = b; }
    public int getForceDark() { return forceDark; }
    public void setForceDark(int f) { forceDark = f; }
    public boolean isAlgorithmicDarkeningAllowed() { return algoDark != 0; }
    public void setAlgorithmicDarkeningAllowed(boolean b) { algoDark = b ? 1 : 0; }
    @Override public void setGeolocationEnabled(boolean b) { geo = b; }
    public void setAppCacheEnabled(boolean b) { appCache = b; }
}
