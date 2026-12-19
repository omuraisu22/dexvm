package com.example.bmcache;
import android.app.Activity; import android.os.Bundle; import android.view.*; import android.widget.*; import android.graphics.*; import android.util.Log;
public class MainActivity extends Activity {
  static class Box extends View {
    int c; Box(android.content.Context x, int c){ super(x); this.c=c; }
    @Override protected void onDraw(Canvas cv){ cv.drawColor(c); }
  }
  static class BmView extends View {
    Bitmap b; BmView(android.content.Context x){ super(x); }
    @Override protected void onDraw(Canvas cv){
      if (b == null) { b = Bitmap.createBitmap(200, 200, Bitmap.Config.ARGB_8888); }
      b.eraseColor(0xff0000ff);                 // blue
      Canvas bc = new Canvas(b); Paint p = new Paint(); p.setColor(0xff00ff00);
      bc.drawRect(0, 0, 200, 100, p);           // top half green
      cv.drawBitmap(b, 0, 0, null);
      Bitmap cp = b.copy(Bitmap.Config.ARGB_8888, false);
      cv.drawBitmap(cp, 0, 200, null);
    }
  }
  @Override protected void onCreate(Bundle s){
    super.onCreate(s);
    LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL);
    Box red = new Box(this, 0xffff0000); red.setLayerType(View.LAYER_TYPE_SOFTWARE, null);
    l.addView(red, new LinearLayout.LayoutParams(-1, 200));
    Box hw = new Box(this, 0xffffff00); hw.setLayerType(View.LAYER_TYPE_HARDWARE, null);
    l.addView(hw, new LinearLayout.LayoutParams(-1, 200));
    l.addView(new BmView(this), new LinearLayout.LayoutParams(-1, 400));
    setContentView(l);
  }
}
