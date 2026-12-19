package com.example.hdrtest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        new Thread(() -> {
            try {
                for (int i = 0; i < 2; i++) {
                    HttpURLConnection c = (HttpURLConnection) new URL("http://127.0.0.1:18765/videoplayback?c=IOS&n=abc&range=0-999&rn=" + i).openConnection();
                    c.setRequestProperty("User-Agent", "com.google.ios.youtube/20.03.02 (iPhone16,2; U; CPU iOS 18_2_1 like Mac OS X;)");
                    c.setRequestProperty("Origin", "https://www.youtube.com");
                    c.setRequestProperty("Referer", "https://www.youtube.com/");
                    c.setRequestProperty("Accept-Encoding", "identity");
                    c.setRequestProperty("Range", "bytes=0-999");
                    if (i == 1) {
                        c.setRequestMethod("POST");
                        c.setDoOutput(true);
                        c.setFixedLengthStreamingMode(2);
                        OutputStream o = c.getOutputStream(); o.write(new byte[]{0x78, 0}); o.close();
                    }
                    int code = c.getResponseCode();
                    InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
                    byte[] buf = new byte[4096]; int n, tot = 0;
                    while ((n = in.read(buf)) > 0) tot += n;
                    Log.i("HT", "req " + i + " code=" + code + " bytes=" + tot + " ctype=" + c.getContentType());
                }
            } catch (Exception e) { Log.i("HT", "ERR " + e); }
            try {
                for (String u : new String[]{"https://repo1.maven.org/maven2/org/mozilla/rhino/maven-metadata.xml?c=WEB&rn=1", "https://repo1.maven.org/maven2/no/such/thing.jar?c=IOS&n=abcdefgh&range=0-99&rn=2"}) {
                    HttpURLConnection c = (HttpURLConnection) new URL(u).openConnection();
                    c.setRequestProperty("User-Agent", "com.google.ios.youtube/20.03.02");
                    c.setRequestProperty("Range", "bytes=0-99");
                    int code = c.getResponseCode();
                    InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
                    int tot = 0; if (in != null) { byte[] buf = new byte[4096]; int n; while ((n = in.read(buf)) > 0) tot += n; }
                    Log.i("HT", "https code=" + code + " bytes=" + tot);
                }
            } catch (Exception e) { Log.i("HT", "ERR2 " + e); }
            Log.i("HT", "DONE");
        }).start();
    }
}
