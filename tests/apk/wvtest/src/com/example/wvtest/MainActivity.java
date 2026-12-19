package com.example.wvtest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.lang.reflect.Field;
import java.lang.reflect.Method;

public class MainActivity extends Activity {
    static void p(String s) { Log.i("W", s); }
    static class H { long a = 0x1122334455667788L; Object o = "hi"; int i = 7; }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        try { p("pkg=" + android.webkit.WebView.getCurrentWebViewPackage()); } catch (Throwable t) { p("pkg ex " + t); }
        try {
            Class<?> uc = Class.forName("sun.misc.Unsafe");
            Object u1 = null, u2 = null;
            try { Method m = uc.getDeclaredMethod("getUnsafe"); u1 = m.invoke(null); } catch (Throwable t) { p("getUnsafe ex " + t); }
            try { Field f = uc.getDeclaredField("theUnsafe"); f.setAccessible(true); u2 = f.get(null); } catch (Throwable t) { p("theUnsafe ex " + t); }
            try { Field f = uc.getDeclaredField("THE_ONE"); f.setAccessible(true); p("THE_ONE=" + (f.get(null) != null)); } catch (Throwable t) { p("THE_ONE ex " + t); }
            p("u1=" + (u1 != null) + " u2=" + (u2 != null));
            Object u = u1 != null ? u1 : u2;
            if (u != null) {
                Method off = uc.getDeclaredMethod("objectFieldOffset", Field.class);
                Method gl = uc.getDeclaredMethod("getLong", Object.class, long.class);
                Method go = uc.getDeclaredMethod("getObject", Object.class, long.class);
                Method gi = uc.getDeclaredMethod("getInt", Object.class, long.class);
                H h = new H();
                long oa = (Long) off.invoke(u, H.class.getDeclaredField("a"));
                long oo = (Long) off.invoke(u, H.class.getDeclaredField("o"));
                long oi = (Long) off.invoke(u, H.class.getDeclaredField("i"));
                p("long=" + Long.toHexString((Long) gl.invoke(u, h, oa)) + " obj=" + go.invoke(u, h, oo) + " int=" + gi.invoke(u, h, oi));
                try { Field am = Class.forName("java.lang.reflect.Executable").getDeclaredField("artMethod"); p("artMethod off=" + off.invoke(u, am)); } catch (Throwable t) { p("artMethod ex " + t); }
            }
        } catch (Throwable t) { p("unsafe ex " + t); }
        try { p("car=" + getContentResolver().acquireContentProviderClient("androidx.car.app.connection")); } catch (Throwable t) { p("car ex " + t); }
        try {
            final android.webkit.WebView w = new android.webkit.WebView(this);
            p("webview=" + w + " ua=" + w.getSettings().getUserAgentString());
            w.getSettings().setJavaScriptEnabled(true);
            w.setWebViewClient(new android.webkit.WebViewClient() {
                @Override public void onPageStarted(android.webkit.WebView v, String u, android.graphics.Bitmap f) { p("started " + u); }
                @Override public void onPageFinished(android.webkit.WebView v, String u) {
                    p("finished " + u + " title=" + v.getTitle() + " cookie=" + android.webkit.CookieManager.getInstance().getCookie(u));
                    v.evaluateJavascript("1+1", new android.webkit.ValueCallback<String>() { public void onReceiveValue(String r) { p("eval=" + r); } });
                }
                @Override public boolean shouldOverrideUrlLoading(android.webkit.WebView v, android.webkit.WebResourceRequest r) { p("override? " + r.getUrl()); return r.getUrl().toString().contains("block"); }
            });
            w.setWebChromeClient(new android.webkit.WebChromeClient() {
                @Override public void onProgressChanged(android.webkit.WebView v, int n) { p("progress " + n); }
                @Override public boolean onConsoleMessage(android.webkit.ConsoleMessage m) { p("console " + m.messageLevel() + " " + m.message()); return true; }
            });
            w.addJavascriptInterface(new Object() {
                @android.webkit.JavascriptInterface public String hello(String s, int n) { p("jsi hello " + s + " " + n); return s + "!" + n; }
                @android.webkit.JavascriptInterface public void ping() { p("jsi ping"); }
            }, "Bridge");
            setContentView(w);
            w.loadDataWithBaseURL("https://example.com/", "<html><body>hi</body></html>", "text/html", "UTF-8", null);
        } catch (Throwable t) { p("webview ex " + t); }
        p("done");
    }
}
