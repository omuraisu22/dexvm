package com.example.wvcount;
import android.app.Activity; import android.os.Bundle; import android.webkit.WebView; import android.widget.FrameLayout;
public class MainActivity extends Activity {
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    FrameLayout f = new FrameLayout(this); setContentView(f);
    WebView a = new WebView(this); f.addView(a); a.loadUrl("https://www.example.org/x");
    WebView c = new WebView(this); f.addView(c); c.loadUrl("https://m.example.net/y");
    f.removeView(a); a.destroy(); a.destroy();
    android.util.Log.i("WVC", "done");
  }
}
