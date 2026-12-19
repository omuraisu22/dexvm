package dexvm.sys.webview;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Rect;
import android.net.Uri;
import android.os.Handler;
import android.view.View;
import android.view.ViewTreeObserver;
import android.webkit.ConsoleMessage;
import android.webkit.JavascriptInterface;
import android.webkit.ValueCallback;
import android.webkit.WebBackForwardList;
import android.webkit.WebChromeClient;
import android.webkit.WebHistoryItem;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.webkit.WebViewProvider;
import java.lang.reflect.Method;
import java.util.HashMap;
import java.util.Map;
import org.json.JSONArray;
import org.json.JSONObject;

/** 1 つの WebView。中身は iPad の WKWebView（Swift がページの上の、この View の場所に重ねる）。
 *  ここは場所を伝え、頼み（読み込み・JS など）を送り、届いた知らせを WebViewClient・WebChromeClient に渡す */
public final class DexWebView extends ProviderBase {
    final WebView wv;
    final WebView.PrivateAccess pa;
    int id;
    final DexSettings settings = new DexSettings(this);
    WebViewClient client = new WebViewClient();
    WebChromeClient chrome;
    String url, title, original;
    int progress;
    volatile boolean jsiSeen;
    boolean canBack, canFwd, destroyed, focused = true, attached, overridesNav;
    int windowVis = View.VISIBLE;
    final HashMap<String, Object> jsObjects = new HashMap<>();
    final HashMap<Integer, ValueCallback<String>> evals = new HashMap<>();
    int nextEval = 1;
    String lastPlace = "";
    Bitmap snap;
    int bg = 0xffffffff;

    DexWebView(WebView wv, WebView.PrivateAccess pa) { this.wv = wv; this.pa = pa; }

    void send(int op, String text) { send(op, text, 0, 0); }
    void send(int op, String text, long a, int x) { if (id != 0 && !destroyed) WV.call(op, id, text, a, x); }

    // MARK: 作る・場所

    final ViewTreeObserver.OnPreDrawListener preDraw = () -> { place(); return true; };
    final ViewTreeObserver.OnScrollChangedListener scrolled = this::place;

    // ログ用: iPad の WKWebView を作った数・消した数（WebView は youtube.com などを丸ごと読むので重い。消し忘れを見つけるため）
    static int made, gone;
    static void count(String what) {
        dexvm.sys.Sys.log("[webview] " + what + "（作った " + made + " 個・消した " + gone + " 個・いま残っている " + (made - gone) + " 個）");
    }
    @Override public void init(Map<String, Object> js, boolean priv) {
        id = WV.register(this);
        synchronized (DexWebView.class) { made++; count("WebView を作りました"); }
        WV.call(WV.CREATE, id, "", 0, 0);
        settings.push();
        if (js != null) for (Map.Entry<String, Object> e : js.entrySet()) addJavascriptInterface(e.getValue(), e.getKey());
    }

    /** 画面の上の場所（px）と、見えている部分。見えない時は「隠す」 */
    void place() {
        if (destroyed) return;
        boolean shown = attached && wv.isShown() && windowVis == View.VISIBLE && focused && wv.getWidth() > 0 && wv.getHeight() > 0 && wv.getAlpha() > 0.01f;
        String s;
        if (!shown) s = "0";
        else {
            int[] loc = new int[2];
            wv.getLocationOnScreen(loc);
            Rect vis = new Rect();
            boolean any = wv.getGlobalVisibleRect(vis);
            // getGlobalVisibleRect は窓の中の座標。窓の位置を足して画面の座標にする
            int[] win = new int[2];
            wv.getLocationInWindow(win);
            int dx = loc[0] - win[0], dy = loc[1] - win[1];
            if (!any) s = "0";
            else s = "1," + loc[0] + "," + loc[1] + "," + wv.getWidth() + "," + wv.getHeight() + ","
                + (vis.left + dx) + "," + (vis.top + dy) + "," + vis.width() + "," + vis.height();
        }
        if (s.equals(lastPlace)) return;
        lastPlace = s;
        send(WV.PLACE, s);
        if (s.equals("0")) { if (attached && !focused) send(WV.SNAP, ""); }
        else if (snap != null) { snap = null; wv.invalidate(); }
    }

    @Override public void onAttachedToWindow() {
        attached = true;
        ViewTreeObserver o = wv.getViewTreeObserver();
        o.addOnPreDrawListener(preDraw);
        o.addOnScrollChangedListener(scrolled);
        place();
    }
    @Override public void onDetachedFromWindow() {
        attached = false;
        ViewTreeObserver o = wv.getViewTreeObserver();
        o.removeOnPreDrawListener(preDraw);
        o.removeOnScrollChangedListener(scrolled);
        place();
    }
    @Override public void onVisibilityChanged(View v, int vis) { place(); }
    @Override public void onWindowVisibilityChanged(int vis) { windowVis = vis; place(); }
    /** ダイアログ・メニューが前に出た（窓が入力を受けなくなった）: 重ねた WKWebView はいつも一番上なので、隠して写真を描く */
    @Override public void onWindowFocusChanged(boolean f) { focused = f; place(); }
    @Override public void onSizeChanged(int w, int h, int ow, int oh) { place(); }
    @Override public boolean setFrame(int l, int t, int r, int b) { boolean c = pa.super_setFrame(l, t, r, b); place(); return c; }
    @Override public void setLayoutParams(android.view.ViewGroup.LayoutParams lp) { pa.super_setLayoutParams(lp); }
    @Override public void onMeasure(int ws, int hs) {
        pa.setMeasuredDimension(size(ws, 480), size(hs, 640));
    }
    static int size(int spec, int def) {
        int m = View.MeasureSpec.getMode(spec), s = View.MeasureSpec.getSize(spec);
        return m == View.MeasureSpec.UNSPECIFIED ? def : s;
    }
    @Override public void onDraw(Canvas c) {
        if (snap != null) { c.drawBitmap(snap, null, new Rect(0, 0, wv.getWidth(), wv.getHeight()), null); return; }
        c.drawColor(bg);
    }
    @Override public void setBackgroundColor(int color) { bg = color; send(WV.SET, WV.join("bg", Integer.toHexString(color))); wv.invalidate(); }
    @Override public boolean requestFocus(int dir, Rect r) { return pa.super_requestFocus(dir, r); }
    @Override public boolean dispatchKeyEvent(android.view.KeyEvent e) { return pa.super_dispatchKeyEvent(e); }
    @Override public android.view.WindowInsets onApplyWindowInsets(android.view.WindowInsets i) { return pa.super_onApplyWindowInsets(i); }
    @Override public boolean performLongClick() { return pa.super_performLongClick(); }
    @Override public boolean onGenericMotionEvent(android.view.MotionEvent e) { return pa.super_onGenericMotionEvent(e); }
    @Override public boolean onHoverEvent(android.view.MotionEvent e) { return pa.super_onHoverEvent(e); }
    @Override public boolean performAccessibilityAction(int a, android.os.Bundle b) { return pa.super_performAccessibilityAction(a, b); }
    @Override public void computeScroll() { pa.super_computeScroll(); }
    @Override public Handler getHandler(Handler h) { return h; }
    @Override public View findFocus(View v) { return v; }
    @Override public WebViewProvider.ViewDelegate getViewDelegate() { return this; }
    @Override public WebViewProvider.ScrollDelegate getScrollDelegate() { return this; }

    // MARK: 頼み

    @Override public WebSettings getSettings() { return settings; }
    @Override public void setWebViewClient(WebViewClient c) {
        client = c == null ? new WebViewClient() : c;
        overridesNav = overrides(client.getClass(), "shouldOverrideUrlLoading", WebView.class, WebResourceRequest.class)
            || overrides(client.getClass(), "shouldOverrideUrlLoading", WebView.class, String.class);
        send(WV.SET, WV.join("nav", overridesNav ? "1" : "0"));
    }
    @Override public WebViewClient getWebViewClient() { return client; }
    @Override public void setWebChromeClient(WebChromeClient c) { chrome = c; }
    @Override public WebChromeClient getWebChromeClient() { return chrome; }
    static boolean overrides(Class<?> c, String name, Class<?>... p) {
        try { return c.getMethod(name, p).getDeclaringClass() != WebViewClient.class; } catch (Throwable t) { return false; }
    }

    @Override public void loadUrl(String u) { loadUrl(u, null); }
    private String lastHost;
    long loadAt; int timed;
    /** ログ用: 読み込みを頼んでから、始まり・終わり・失敗・最初の JS からの呼び出しまでの時間（1 回の読み込みで 4 行まで） */
    void timing(String what) {
        if (loadAt == 0 || timed >= 4 || loads > 30) return;
        timed++;
        dexvm.sys.Sys.log("[webview] " + id + " 番: " + what + "（読み込みを頼んでから " + (android.os.SystemClock.uptimeMillis() - loadAt) + " ms・" + Thread.currentThread().getName() + "）");
    }
    /**
     * ログ用: 読み込みを頼まれた。どの読み込み方か・場所の名前（ホストだけ。パスや項目は出さない）・中身の大きさを 1 行出し、
     * 時間の計りを始める。step56f は loadUrl の時だけ計っていて、loadDataWithBaseURL で読むアプリ（NewPipe Enhanced）では
     * 1 行も出なかった
     */
    private int loads;   // ログは 1 つの WebView で 30 回の読み込みまで（同じページを何度も読むアプリでログがあふれないように）
    void startLoad(String how, String u, int bytes) {
        String h = null;
        try { h = u == null ? null : android.net.Uri.parse(u).getHost(); } catch (Throwable t) {}
        if (h == null || h.isEmpty()) h = u != null && u.startsWith("about:") ? "about:blank" : "名前なし";
        if (++loads <= 30) dexvm.sys.Sys.log("[webview] " + id + " 番が読みます: " + h + "（" + how + (bytes >= 0 ? "・中身 " + (bytes + 1023) / 1024 + " KB" : "") + "・" + Thread.currentThread().getName() + "）");
        lastHost = h;
        loadAt = android.os.SystemClock.uptimeMillis(); timed = 0; jsiSeen = false;
    }
    @Override public void loadUrl(String u, Map<String, String> headers) {
        if (u == null) return;
        if (u.startsWith("javascript:")) { evaluateJavaScript(Uri.decode(u.substring(11)), null); return; }
        startLoad("loadUrl", u, -1);
        StringBuilder sb = new StringBuilder(u);
        if (headers != null) for (Map.Entry<String, String> e : headers.entrySet()) sb.append(WV.SEP).append(e.getKey()).append(WV.SEP).append(e.getValue());
        url = original = u;
        send(WV.LOAD, sb.toString());
    }
    @Override public void postUrl(String u, byte[] body) {
        startLoad("postUrl", u, body == null ? 0 : body.length);
        url = original = u;
        send(WV.LOAD, WV.join(u, "\u0000post", android.util.Base64.encodeToString(body == null ? new byte[0] : body, android.util.Base64.NO_WRAP)));
    }
    @Override public void loadData(String data, String mime, String enc) {
        if (enc != null && enc.equalsIgnoreCase("base64")) {
            try { data = new String(android.util.Base64.decode(data, 0), "UTF-8"); } catch (Throwable t) {}
        } else if (data != null && data.contains("%")) {
            try { data = Uri.decode(data); } catch (Throwable t) {}
        }
        loadDataWithBaseURL("about:blank", data, mime, "UTF-8", null);
    }
    @Override public void loadDataWithBaseURL(String base, String data, String mime, String enc, String history) {
        if (base == null || base.isEmpty()) base = "about:blank";
        startLoad("loadDataWithBaseURL", base, data == null ? 0 : data.length());
        url = base; original = base;
        send(WV.HTML, WV.join(base, mime == null ? "text/html" : mime, enc == null ? "UTF-8" : enc, data == null ? "" : data));
    }
    @Override public void evaluateJavaScript(String js, ValueCallback<String> cb) {
        int n = nextEval++;
        if (cb != null) evals.put(n, cb);
        send(WV.EVAL, js, n, cb != null ? 1 : 0);
    }
    @Override public void goBack() { send(WV.NAV, "", 0, 1); }
    @Override public void goForward() { send(WV.NAV, "", 0, 2); }
    @Override public void goBackOrForward(int steps) { send(WV.NAV, String.valueOf(steps), 0, 6); }
    @Override public boolean canGoBack() { return canBack; }
    @Override public boolean canGoForward() { return canFwd; }
    @Override public boolean canGoBackOrForward(int steps) { return steps == 0 || (steps < 0 ? canBack : canFwd); }
    @Override public void reload() { send(WV.NAV, "", 0, 3); }
    @Override public void stopLoading() { send(WV.NAV, "", 0, 4); }
    @Override public void clearHistory() {}
    @Override public void clearCache(boolean disk) { send(WV.NAV, disk ? "disk" : "", 0, 5); }
    @Override public void onPause() {}
    @Override public void onResume() {}
    @Override public String getUrl() { return url; }
    @Override public String getOriginalUrl() { return original; }
    @Override public String getTitle() { return title; }
    @Override public int getProgress() { return progress; }
    @Override public Bitmap getFavicon() { return null; }
    @Override public WebBackForwardList copyBackForwardList() {
        final String u = url, t = title;
        final HistoryItemBase item = url == null ? null : new HistoryItemBase() {
            @Override public String getUrl() { return u; }
            @Override public String getOriginalUrl() { return u; }
            @Override public String getTitle() { return t; }
        };
        return new BackForwardBase() {
            @Override public int getCurrentIndex() { return item == null ? -1 : 0; }
            @Override public WebHistoryItem getCurrentItem() { return item; }
            @Override public WebHistoryItem getItemAtIndex(int i) { return i == 0 ? item : null; }
            @Override public int getSize() { return item == null ? 0 : 1; }
        };
    }
    @Override public void destroy() {
        if (destroyed) return;
        send(WV.DESTROY, "");
        destroyed = true;
        synchronized (DexWebView.class) { gone++; count("WebView を消しました"); }
        WV.unregister(id);
        for (ValueCallback<String> cb : evals.values()) try { cb.onReceiveValue(null); } catch (Throwable t) {}
        evals.clear();
    }

    // MARK: JavaScript から呼べる Java の物

    @Override public void addJavascriptInterface(Object o, String name) {
        if (o == null || name == null) return;
        jsObjects.put(name, o);
        StringBuilder ms = new StringBuilder();
        for (Method m : o.getClass().getMethods()) {
            if (!m.isAnnotationPresent(JavascriptInterface.class)) continue;
            if (ms.length() > 0) ms.append(',');
            ms.append(m.getName());
        }
        send(WV.JSI, WV.join(name, ms.toString()), 0, 1);
    }
    @Override public void removeJavascriptInterface(String name) {
        jsObjects.remove(name);
        send(WV.JSI, WV.join(name, ""), 0, 0);
    }

    /** JS からの呼び出し（JS はこの答えを待っている）。答えは JSON（void は undefined、例外は !err） */
    String callJava(String obj, String method, String argsJson) {
        Object o = jsObjects.get(obj);
        if (o == null) return "!err";
        JSONArray args;
        try { args = new JSONArray(argsJson); } catch (Throwable t) { args = new JSONArray(); }
        Method found = null;
        for (Method m : o.getClass().getMethods())
            if (m.getName().equals(method) && m.isAnnotationPresent(JavascriptInterface.class) && m.getParameterTypes().length == args.length()) { found = m; break; }
        if (found == null) return "!err";
        Class<?>[] pt = found.getParameterTypes();
        Object[] a = new Object[pt.length];
        for (int i = 0; i < pt.length; i++) a[i] = conv(args.opt(i), pt[i]);
        try {
            Object r = found.invoke(o, a);
            if (found.getReturnType() == void.class) return "undefined";
            if (r == null) return "null";
            if (r instanceof String) return JSONObject.quote((String) r);
            if (r instanceof Number || r instanceof Boolean) return r.toString();
            if (r instanceof Character) return JSONObject.quote(r.toString());
            return "null";   // Android も、ほかの物は JS へは渡さない
        } catch (Throwable t) {
            android.util.Log.w("chromium", "JavascriptInterface " + obj + "." + method + ": " + (t.getCause() != null ? t.getCause() : t));
            return "!err";
        }
    }
    static Object conv(Object v, Class<?> t) {
        boolean nul = v == null || v == JSONObject.NULL;
        if (t == String.class) return nul ? null : (v instanceof Double && ((Double) v) == Math.floor((Double) v) && !Double.isInfinite((Double) v) ? String.valueOf(((Double) v).longValue()) : v.toString());
        double d = 0;
        if (v instanceof Number) d = ((Number) v).doubleValue();
        else if (v instanceof Boolean) d = ((Boolean) v) ? 1 : 0;
        else if (v instanceof String) { try { d = Double.parseDouble((String) v); } catch (Throwable e) { d = 0; } }
        if (t == int.class || t == Integer.class) return (int) d;
        if (t == long.class || t == Long.class) return (long) d;
        if (t == double.class || t == Double.class) return d;
        if (t == float.class || t == Float.class) return (float) d;
        if (t == short.class || t == Short.class) return (short) d;
        if (t == byte.class || t == Byte.class) return (byte) d;
        if (t == char.class || t == Character.class) return (char) d;
        if (t == boolean.class || t == Boolean.class) return v instanceof Boolean ? v : d != 0;
        return nul ? null : (t.isInstance(v) ? v : null);
    }

    // MARK: 届いた知らせ

    static final class Req implements WebResourceRequest {
        final Uri u; final boolean main, gesture, redirect;
        Req(String url, boolean main, boolean gesture, boolean redirect) { u = Uri.parse(url); this.main = main; this.gesture = gesture; this.redirect = redirect; }
        @Override public Uri getUrl() { return u; }
        @Override public boolean isForMainFrame() { return main; }
        @Override public boolean isRedirect() { return redirect; }
        @Override public boolean hasGesture() { return gesture; }
        @Override public String getMethod() { return "GET"; }
        @Override public Map<String, String> getRequestHeaders() { return new HashMap<>(); }
    }
    static final class Err extends WebResourceError {
        final int code; final String desc;
        Err(int c, String d) { code = c; desc = d; }
        @Override public int getErrorCode() { return code; }
        @Override public CharSequence getDescription() { return desc; }
    }

    void onEvent(String[] f) {
        String k = f[0];
        switch (k) {
            case "start":
                timing("読み始め");
                url = f[2]; progress = 10;
                client.onPageStarted(wv, url, null);
                break;
            case "finish":
                timing("読み終わり");
                url = f[2]; progress = 100;
                client.onPageFinished(wv, url);
                break;
            case "commit":
                client.onPageCommitVisible(wv, f[2]);
                break;
            case "progress":
                progress = Integer.parseInt(f[2]);
                if (chrome != null) chrome.onProgressChanged(wv, progress);
                break;
            case "title":
                title = f[2];
                if (chrome != null) chrome.onReceivedTitle(wv, title);
                break;
            case "hist": {
                canBack = f[2].equals("1"); canFwd = f[3].equals("1");
                String nu = f.length > 4 ? f[4] : url;
                boolean reload = nu != null && nu.equals(url) && f.length > 5 && f[5].equals("1");
                url = nu;
                client.doUpdateVisitedHistory(wv, url, reload);
                break;
            }
            case "error": {
                timing("読み込みの失敗 " + (f.length > 3 ? f[3] : ""));
                Req r = new Req(f[2], f.length > 5 && f[5].equals("1"), false, false);
                client.onReceivedError(wv, r, new Err(Integer.parseInt(f[3]), f[4]));
                break;
            }
            case "nav": {
                long token = Long.parseLong(f[2]);
                boolean ov = false;
                try {
                    Req r = new Req(f[3], f.length > 4 && f[4].equals("1"), f.length > 5 && f[5].equals("1"), f.length > 6 && f[6].equals("1"));
                    ov = client.shouldOverrideUrlLoading(wv, r);
                } catch (Throwable t) { android.util.Log.w("chromium", "shouldOverrideUrlLoading: " + t); }
                WV.call(WV.REPLY, id, ov ? "1" : "0", token, 2);
                break;
            }
            case "jsi": {
                if (!jsiSeen) { jsiSeen = true; timing("ページの JS から Java の呼び出し"); }
                long token = Long.parseLong(f[2]);
                String r = callJava(f[3], f[4], f.length > 5 ? f[5] : "[]");
                WV.call(WV.REPLY, id, r, token, 0);
                break;
            }
            case "eval": {
                ValueCallback<String> cb = evals.remove(Integer.parseInt(f[2]));
                if (cb != null) cb.onReceiveValue(f.length > 3 ? f[3] : "null");
                break;
            }
            case "console": {
                ConsoleMessage.MessageLevel lv = ConsoleMessage.MessageLevel.LOG;
                try { lv = ConsoleMessage.MessageLevel.valueOf(f[2].toUpperCase()); } catch (Throwable t) {}
                ConsoleMessage cm = new ConsoleMessage(f[3], f.length > 5 ? f[5] : "", f.length > 4 ? parseInt(f[4]) : 0, lv);
                boolean done = chrome != null && chrome.onConsoleMessage(cm);
                if (!done) android.util.Log.i("chromium", "[INFO:CONSOLE(" + cm.lineNumber() + ")] \"" + cm.message() + "\", source: " + cm.sourceId());
                break;
            }
            case "snap": {
                try {
                    byte[] b = android.util.Base64.decode(f[2], 0);
                    snap = BitmapFactory.decodeByteArray(b, 0, b.length);
                } catch (Throwable t) { snap = null; }
                if (!lastPlace.equals("0")) snap = null;   // もう前に出ている
                wv.invalidate();
                break;
            }
            case "gone":   // iPad が WKWebView のプロセスを止めた
                android.util.Log.w("chromium", "WebView の中身が止められました: " + (f.length > 2 ? f[2] : ""));
                try { client.onRenderProcessGone(wv, null); } catch (Throwable t) {}
                break;
            default:
                break;
        }
    }
    static int parseInt(String s) { try { return Integer.parseInt(s); } catch (Throwable t) { return 0; } }
}
