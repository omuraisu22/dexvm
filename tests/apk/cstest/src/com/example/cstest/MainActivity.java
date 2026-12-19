package com.example.cstest;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.net.URLEncoder;
import java.net.URLDecoder;
import java.nio.charset.Charset;

public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        String[] names = {"UTF_8", "utf8", "UTF-8", "Utf 8", "utf-16le", "UTF_16BE", "ISO_8859_1", "iso-8859-01", "latin1", "US_ASCII", "ascii", "bogus", "UTF-9"};
        for (String n : names) {
            String r;
            try { r = "ok " + URLEncoder.encode("a b/あ", n) + " cs=" + Charset.forName(n).name() + " supported=" + Charset.isSupported(n); }
            catch (Throwable t) { r = "err " + t.getClass().getSimpleName(); }
            Log.i("CS", n + ": " + r);
        }
        try { Log.i("CS", "decode " + URLDecoder.decode("%E3%81%82", "UTF_8")); } catch (Throwable t) { Log.i("CS", "decode err " + t); }
        Log.i("CS", "DONE");
    }
}
