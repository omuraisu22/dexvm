package com.example.wvdata;
import android.app.Activity; import android.os.*; import android.util.Log; import android.webkit.*;
/** 主のスレッドが忙しい間に、ページの JS が Java を呼ぶ。本物の Android では JavaBridge スレッドで受けるので、
 *  「準備できた」の知らせ（主へ post）は、後から期限が来る見張り（2 秒）より先に届く */
public class MainActivity extends Activity {
  static void p(String s) { Log.i("WB", s); }
  volatile boolean ready, timedOut;
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    final Handler h = new Handler(Looper.getMainLooper());
    WebView w = new WebView(this);
    w.getSettings().setJavaScriptEnabled(true);
    w.addJavascriptInterface(new Object() {
      @JavascriptInterface public String hello(String s, int n) {
        p("bridge call on thread " + Thread.currentThread().getName() + " main=" + (Looper.myLooper() == Looper.getMainLooper()));
        h.post(() -> { if (!timedOut) { ready = true; p("ready before timeout"); } });
        return s + n;
      }
    }, "Bridge");
    setContentView(w);
    w.loadDataWithBaseURL("https://www.youtube.com/", "<html><body><script>Bridge.hello(\"x\",1)</script></body></html>", "text/html", "UTF-8", null);
    h.postDelayed(() -> { if (!ready) { timedOut = true; p("TIMED OUT (bridge waited for main)"); } p("WB: done ready=" + ready); }, 2000);
    // 起動時の重い仕事のまね: 主のスレッドを 3 秒ふさぐ
    long end = SystemClock.uptimeMillis() + 3000;
    while (SystemClock.uptimeMillis() < end) { }
    p("main thread free again");
  }
}
