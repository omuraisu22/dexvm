package com.example.cursortest;
import android.app.Activity;
import android.graphics.Paint;
import android.os.Bundle;
import android.text.SpannableStringBuilder;
import android.text.SpannedString;
import android.util.Log;
import android.widget.EditText;
import android.widget.TextView;
public class MainActivity extends Activity {
  static void t(String name, java.util.concurrent.Callable<Object> c) {
    try { Log.i("CT", name + " = " + c.call()); } catch (Throwable e) { Log.i("CT", name + " ! " + e); }
  }
  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    final Paint p = new Paint();
    final String s = "こんにちは world";
    t("String", () -> p.getTextRunCursor(s, 0, s.length(), false, 3, Paint.CURSOR_AFTER));
    t("char[]", () -> p.getTextRunCursor(s.toCharArray(), 0, s.length(), false, 3, Paint.CURSOR_AFTER));
    t("SSB", () -> p.getTextRunCursor(new SpannableStringBuilder(s), 0, s.length(), false, 3, Paint.CURSOR_AFTER));
    t("SpannedString", () -> p.getTextRunCursor(new SpannedString(s), 0, s.length(), false, 3, Paint.CURSOR_AFTER));
    t("StringBuilder", () -> p.getTextRunCursor(new StringBuilder(s), 0, s.length(), false, 3, Paint.CURSOR_AFTER));
    final EditText et = new EditText(this);
    et.setText(s);
    setContentView(et);
    et.post(() -> {
      t("layout", () -> String.valueOf(et.getLayout()));
      t("offsetForPosition", () -> et.getOffsetForPosition(60, 20));
      t("offsetForPosition far", () -> et.getOffsetForPosition(2000, 20));
      t("layout.getOffsetForHorizontal", () -> et.getLayout() == null ? "no layout" : et.getLayout().getOffsetForHorizontal(0, 50f));
      t("layout.getOffsetToRightOf", () -> et.getLayout() == null ? "no layout" : et.getLayout().getOffsetToRightOf(2));
      et.setText("");
      t("empty offsetForPosition", () -> et.getOffsetForPosition(60, 20));
      Log.i("CT", "DONE");
    });
  }
}
