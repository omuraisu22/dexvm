package dexvm.sys.webview;

import android.os.Handler;
import android.os.Looper;
import dexvm.sys.Sys;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;

/** WebView の本体は iPad の本物の WKWebView（Swift が、ページの上の WebView の場所に重ねる）。
 *  Java → ページ（web/webview.js）→ Swift と頼み、知らせ（読み込みの始まり・終わり・JS の結果など）は主の Looper で拾う */
public final class WV {
    // web/webview.js と同じ番号（Sys.media の 100 番台）
    static final int CAN = 100, CREATE = 101, PLACE = 102, LOAD = 103, HTML = 104, EVAL = 105, NAV = 106, SET = 107,
        DESTROY = 108, JSI = 109, POLL = 110, REPLY = 111, COOKIE = 112, CLEAR_COOKIES = 113, SNAP = 114;
    static final char SEP = '\u001f';

    public static boolean installed;
    static int nextId = 1;
    static final HashMap<Integer, DexWebView> views = new HashMap<>();
    static Handler main;
    static byte[] pollBuf = new byte[64 * 1024];
    static volatile boolean polling;

    /** ページが重ねる WebView を出せる時だけ、本物の WebViewFactory に自分の係を入れる（出せなければ「WebView が無い端末」のまま） */
    public static void install() {
        try {
            if (call(CAN, 0, null, 0, 0) != 1) { Sys.log("WebView: このページでは重ねる WebView を出せません（WebView の無い端末として動かします）"); return; }
            java.lang.reflect.Field f = android.webkit.WebViewFactory.class.getDeclaredField("sProviderInstance");
            f.setAccessible(true);
            f.set(null, new DexFactory());
            installed = true;
            Sys.log("WebView: iPad の WKWebView を重ねて使います");
        } catch (Throwable t) {
            Sys.log("WebView を入れられなかった: " + t);
        }
    }

    static byte[] utf8(String s) { return s == null ? new byte[0] : s.getBytes(StandardCharsets.UTF_8); }
    static int call(int op, int id, String s, long a, int x) {
        byte[] b = utf8(s);
        return Sys.media(op, id, b, 0, b.length, a, x);
    }
    static String join(String... parts) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < parts.length; i++) { if (i > 0) sb.append(SEP); sb.append(parts[i] == null ? "" : parts[i]); }
        return sb.toString();
    }

    static int register(DexWebView v) {
        int id;
        synchronized (views) { id = nextId++; views.put(id, v); }
        startPolling();
        return id;
    }
    static void unregister(int id) { synchronized (views) { views.remove(id); } }
    static DexWebView view(int id) { synchronized (views) { return views.get(id); } }

    /** スレッドありの版: 本物の Android と同じく、JS からの Java 呼び出し（@JavascriptInterface）は主のスレッドでなく
     *  「JavaBridge」スレッドで受ける。主のスレッドが忙しくても JS の呼び出しが待たされない（読み込みの知らせは主のスレッドのまま） */
    static Boolean threaded;
    static Handler bridge;
    static boolean threaded() {
        if (threaded == null) {
            boolean t = false;
            try { t = "1".equals(Sys.app("threads")); } catch (Throwable e) {}
            threaded = t;
        }
        return threaded;
    }

    /** 知らせを 30ms ごとに拾う（WebView がある間だけ）。スレッドなしの版は主の Looper で、スレッドありの版は知らせ係のスレッドで */
    static void startPolling() {
        synchronized (views) {
            if (polling) return;
            if (main == null) main = new Handler(Looper.getMainLooper());
            polling = true;
        }
        if (!threaded()) { main.post(POLL_TASK); return; }
        if (bridge == null) {
            android.os.HandlerThread ht = new android.os.HandlerThread("JavaBridge");
            ht.start();
            bridge = new Handler(ht.getLooper());
        }
        Thread t = new Thread(() -> {
            byte[] buf = new byte[64 * 1024];
            while (true) {
                int n = 0;
                for (int k = 0; k < 64; k++) {
                    int r = Sys.media(POLL, 0, buf, 0, buf.length, 0, 0);
                    if (r < 0) { buf = new byte[-r + 1024]; continue; }
                    if (r == 0) break;
                    n++;
                    final String[] f = new String(buf, 0, r, StandardCharsets.UTF_8).split(String.valueOf(SEP), -1);
                    // JS の呼び出しは JavaBridge で、ほかは主のスレッドで（届いた順のまま）
                    Handler h = f.length > 0 && f[0].equals("jsi") ? bridge : main;
                    h.post(() -> { try { dispatch(f); } catch (Throwable e) { Sys.log("WebView の知らせで例外: " + e); } });
                }
                synchronized (views) { if (views.isEmpty() && n == 0) { polling = false; return; } }
                try { Thread.sleep(n > 0 ? 5 : 30); } catch (InterruptedException e) { }
            }
        }, "WebViewEvents");
        t.setDaemon(true);
        t.start();
    }
    static final Runnable POLL_TASK = new Runnable() {
        @Override public void run() {
            int n = 0;
            for (int k = 0; k < 64; k++) {
                int r = Sys.media(POLL, 0, pollBuf, 0, pollBuf.length, 0, 0);
                if (r < 0) { pollBuf = new byte[-r + 1024]; continue; }
                if (r == 0) break;
                n++;
                String ev = new String(pollBuf, 0, r, StandardCharsets.UTF_8);
                try { dispatch(ev.split(String.valueOf(SEP), -1)); } catch (Throwable t) { Sys.log("WebView の知らせで例外: " + t); }
            }
            synchronized (views) { if (views.isEmpty() && n == 0) { polling = false; return; } }
            main.postDelayed(this, n > 0 ? 5 : 30);
        }
    };

    static void dispatch(String[] f) {
        if (f.length < 2) return;
        if (f[0].equals("cookies")) { DexCookies.get().fromPage(f); return; }
        int id;
        try { id = Integer.parseInt(f[1]); } catch (NumberFormatException e) { return; }
        DexWebView v = view(id);
        if (v == null) {
            // 消えた WebView への JS の呼び出し・移動の問い合わせには、すぐ答える（ページの JS を止めたままにしない）
            if (f[0].equals("jsi") && f.length > 2) call(REPLY, 0, "null", Long.parseLong(f[2]), 0);
            if (f[0].equals("nav") && f.length > 2) call(REPLY, 0, "", Long.parseLong(f[2]), 2);
            return;
        }
        v.onEvent(f);
    }
}
