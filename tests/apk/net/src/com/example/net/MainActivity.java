package com.example.net;

import android.app.Activity;
import android.os.Bundle;
import android.widget.EditText;
import android.widget.TextView;
import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.InetAddress;
import java.net.Socket;
import java.net.URL;
import javax.net.ssl.SSLSocketFactory;

public class MainActivity extends Activity {
    TextView status, out;
    EditText url;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.main);
        status = (TextView) findViewById(R.id.status);
        out = (TextView) findViewById(R.id.out);
        url = (EditText) findViewById(R.id.url);
        findViewById(R.id.get).setOnClickListener(v -> run(this::get));
        findViewById(R.id.dns).setOnClickListener(v -> run(this::dns));
        findViewById(R.id.sock).setOnClickListener(v -> run(this::sock));
    }

    interface Job { String go(String u) throws Exception; }

    void run(Job j) {
        final String u = url.getText().toString().trim();
        status.setText("通信中…");
        out.setText("");
        new Thread(() -> {
            long t0 = System.currentTimeMillis();
            String r, s;
            try { r = j.go(u); s = "できました（" + (System.currentTimeMillis() - t0) + " ms）"; }
            catch (Exception e) { r = e.toString(); s = "エラー"; }
            final String rr = r, ss = s;
            runOnUiThread(() -> { status.setText(ss); out.setText(rr); });
        }).start();
    }

    String get(String u) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(u).openConnection();
        c.setConnectTimeout(15000);
        c.setReadTimeout(15000);
        int code = c.getResponseCode();
        StringBuilder sb = new StringBuilder();
        sb.append(code).append(' ').append(c.getResponseMessage()).append('\n');
        sb.append("種類: ").append(c.getContentType()).append('\n');
        InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
        BufferedReader r = new BufferedReader(new InputStreamReader(in, "UTF-8"));
        String line; int n = 0; StringBuilder page = new StringBuilder();
        while ((line = r.readLine()) != null) { page.append(line).append('\n'); n++; }
        r.close();
        String p = page.toString();
        int a = p.indexOf("<title>"), z = p.indexOf("</title>");
        if (a >= 0 && z > a) sb.append("題名: ").append(p.substring(a + 7, z).trim()).append('\n');
        sb.append(n).append(" 行・").append(p.length()).append(" 文字\n\n");
        sb.append(p.length() > 1500 ? p.substring(0, 1500) + "…" : p);
        c.disconnect();
        return sb.toString();
    }

    String dns(String u) throws Exception {
        String host = u.contains("://") ? new URL(u).getHost() : u;
        StringBuilder sb = new StringBuilder(host).append(" の IP アドレス:\n");
        for (InetAddress a : InetAddress.getAllByName(host)) sb.append(a.getHostAddress()).append('\n');
        return sb.toString();
    }

    String sock(String u) throws Exception {
        URL x = new URL(u);
        boolean tls = x.getProtocol().equals("https");
        int port = x.getPort() > 0 ? x.getPort() : (tls ? 443 : 80);
        Socket s = new Socket(x.getHost(), port);
        if (tls) s = ((SSLSocketFactory) SSLSocketFactory.getDefault()).createSocket(s, x.getHost(), port, true);
        s.setSoTimeout(15000);
        OutputStream o = s.getOutputStream();
        o.write(("HEAD " + (x.getFile().isEmpty() ? "/" : x.getFile()) + " HTTP/1.1\r\nHost: " + x.getHost() + "\r\nConnection: close\r\n\r\n").getBytes("UTF-8"));
        BufferedReader r = new BufferedReader(new InputStreamReader(s.getInputStream(), "UTF-8"));
        StringBuilder sb = new StringBuilder("Socket でつなぎました: " + s.getInetAddress() + ":" + s.getPort() + "\n\n");
        String line;
        while ((line = r.readLine()) != null) sb.append(line).append('\n');
        s.close();
        return sb.toString();
    }
}
