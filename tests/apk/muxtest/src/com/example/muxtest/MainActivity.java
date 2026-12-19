package com.example.muxtest;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.util.Log;
import java.io.InputStream;
import org.schabi.newpipe.streams.io.SharpStream;
import org.schabi.newpipe.streams.io.StoredFileHelper;
import us.shandian.giga.get.DownloadMission;
import us.shandian.giga.io.FileStreamSAF;
import us.shandian.giga.postprocessing.Postprocessing;

/** NewPipe のダウンロードの最後（映像と音の合成）を、本物の NewPipe の部品で、本物と同じ fd の開き方で試す */
public class MainActivity extends Activity {
    static void L(String s) { Log.i("R", "MUX " + s); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), 7);
    }
    @Override protected void onActivityResult(int req, int code, Intent data) {
        if (req != 7 || code != RESULT_OK) { L("no tree"); return; }
        new Thread(() -> {
            try { run(data.getData()); } catch (Throwable e) { L("FAIL " + e); Log.e("R", "x", e); }
        }).start();
    }
    byte[] asset(String n) throws Exception {
        InputStream in = getAssets().open(n);
        java.io.ByteArrayOutputStream o = new java.io.ByteArrayOutputStream();
        byte[] buf = new byte[8192]; int k;
        while ((k = in.read(buf)) > 0) o.write(buf, 0, k);
        in.close(); return o.toByteArray();
    }
    void run(Uri tree) throws Exception {
        getContentResolver().takePersistableUriPermission(tree, Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
        Uri dir = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree));
        Uri f = DocumentsContract.createDocument(getContentResolver(), dir, "video/mp4", "mux test.mp4");
        L("created " + f);
        byte[] v = asset("v.mp4"), a = asset("a.m4a");
        // ダウンロード: 映像と音を同じファイルに続けて書く（NewPipe も 1 つのファイルに並べて置く）
        SharpStream w = new FileStreamSAF(getContentResolver(), f);
        w.write(v); w.write(a); w.close();
        L("raw " + new java.io.File("/storage/emulated/0/Download/mux test.mp4").length());
        Postprocessing alg = Postprocessing.getAlgorithm("mp4D-mp4", new String[0], null);
        alg.setTemporalDir(getCacheDir());
        StoredFileHelper sf = new StoredFileHelper(this, f, "video/mp4");
        DownloadMission m = new DownloadMission(new String[]{"v", "a"}, sf, 'v', alg);
        m.offsets = new long[]{0, v.length};
        m.nearLength = v.length + a.length;
        long t0 = System.currentTimeMillis();
        try { alg.run(m); } catch (Throwable e) { L("run threw " + e); Log.e("R", "run", e); }
        L("run done " + (System.currentTimeMillis() - t0) + " ms err " + m.errCode + " " + m.errObject);
        java.io.File out = new java.io.File("/storage/emulated/0/Download/mux test.mp4");
        java.io.FileInputStream in = new java.io.FileInputStream(out);
        byte[] all = new byte[(int) out.length()]; int got = 0, k;
        while (got < all.length && (k = in.read(all, got, all.length - got)) > 0) got += k;
        in.close();
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i + 8 <= all.length; ) {
            long n = ((all[i] & 255L) << 24) | ((all[i+1] & 255) << 16) | ((all[i+2] & 255) << 8) | (all[i+3] & 255);
            sb.append(new String(all, i + 4, 4, "ISO-8859-1")).append('(').append(n).append(") ");
            if (n < 8) break; i += n;
        }
        L("final " + all.length + " boxes " + sb);
        L("done");
    }
}
