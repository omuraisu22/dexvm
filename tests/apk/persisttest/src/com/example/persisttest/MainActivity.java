package com.example.persisttest;

import android.app.Activity;
import android.content.ContentValues;
import android.content.SharedPreferences;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;
import android.os.Bundle;
import android.os.Environment;
import android.util.Log;
import java.io.*;
import java.util.zip.CRC32;

/** 2 回動かして、1 回目に書いた物（設定・ファイル・データベース・大きいファイル）が 2 回目に残っているか見る */
public class MainActivity extends Activity {
    static void log(String s) { Log.i("PT", s); System.out.println("PT: " + s); }
    static class Db extends SQLiteOpenHelper {
        Db(Activity a) { super(a, "pt.db", null, 1); }
        public void onCreate(SQLiteDatabase db) { db.execSQL("CREATE TABLE t (id INTEGER PRIMARY KEY, v TEXT)"); log("db onCreate"); }
        public void onUpgrade(SQLiteDatabase db, int o, int n) {}
    }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        try { run(); } catch (Throwable t) { log("ERROR " + t); t.printStackTrace(); }
        log("DONE");
    }
    void run() throws Exception {
        SharedPreferences sp = getSharedPreferences("pt", MODE_PRIVATE);
        int n = sp.getInt("count", 0);
        log("prefs count=" + n);
        sp.edit().putInt("count", n + 1).commit();

        File f = new File(getFilesDir(), "note.txt");
        log("file exists=" + f.exists() + " text=" + (f.exists() ? read(f) : "-"));
        try (FileOutputStream o = new FileOutputStream(f)) { o.write(("run " + (n + 1)).getBytes("UTF-8")); }
        File g = new File(getFilesDir(), "sub/dir/x.bin");
        g.getParentFile().mkdirs();
        try (FileOutputStream o = new FileOutputStream(g, true)) { o.write(new byte[] { (byte) n }); }
        log("append len=" + g.length());
        File tmp = new File(getFilesDir(), "tmp.txt");
        try (FileOutputStream o = new FileOutputStream(tmp)) { o.write("tmp".getBytes()); }
        File ren = new File(getFilesDir(), "renamed.txt");
        log("rename=" + tmp.renameTo(ren) + " renamed exists=" + ren.exists() + " tmp exists=" + tmp.exists());

        Db h = new Db(this);
        SQLiteDatabase db = h.getWritableDatabase();
        Cursor c = db.rawQuery("SELECT count(*), group_concat(v) FROM t", null);
        c.moveToFirst(); log("db rows=" + c.getInt(0) + " vals=" + c.getString(1)); c.close();
        db.beginTransaction();
        for (int i = 0; i < 200; i++) { ContentValues cv = new ContentValues(); cv.put("v", "r" + (n + 1) + "_" + i); db.insert("t", null, cv); }
        db.setTransactionSuccessful(); db.endTransaction();
        db.delete("t", "v LIKE ?", new String[] { "r%\\_1__" });
        c = db.rawQuery("SELECT count(*) FROM t", null); c.moveToFirst(); log("db rows after=" + c.getInt(0)); c.close();
        h.close();
        log("db file exists=" + getDatabasePath("pt.db").exists() + " len>0=" + (getDatabasePath("pt.db").length() > 0));

        // 名前に空白・+・%・日本語があるファイル（iPad のアプリへ場所を送るときに崩れないか）
        File odd = new File(getFilesDir(), "a b+c%20 日本/メモ 1+1.txt");
        log("odd exists=" + odd.exists() + " len=" + odd.length());
        odd.getParentFile().mkdirs();
        try (FileOutputStream o = new FileOutputStream(odd)) { o.write(("odd " + (n + 1)).getBytes("UTF-8")); }

        File ext = getExternalFilesDir(null);
        File e = new File(ext, "ext.txt");
        log("ext exists=" + e.exists());
        try (FileOutputStream o = new FileOutputStream(e)) { o.write("ext".getBytes()); }

        // 大きいファイル（12 MB）: 共有ストレージの Download に書いて、読み直して確かめる
        File dl = new File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), "pt-big.bin");
        log("big exists=" + dl.exists() + " len=" + dl.length() + (dl.exists() ? " crc=" + crc(dl) : ""));
        dl.getParentFile().mkdirs();
        CRC32 w = new CRC32();
        try (RandomAccessFile r = new RandomAccessFile(dl, "rw")) {
            r.setLength(0);
            byte[] buf = new byte[65536];
            for (int i = 0; i < 192; i++) {
                for (int k = 0; k < buf.length; k++) buf[k] = (byte) (k * 31 + i * 7 + n);
                r.write(buf); w.update(buf);
            }
            // 途中を書き換える
            r.seek(1000); byte[] patch = "PATCH".getBytes(); r.write(patch);
        }
        log("big written len=" + dl.length() + " crc=" + crc(dl));
        File dl2 = new File(dl.getParentFile(), "pt-big2.bin");
        dl2.delete();
        log("big rename=" + dl.renameTo(dl2) + " len=" + dl2.length() + " crc=" + crc(dl2));
        log("big rename back=" + dl2.renameTo(dl));
    }
    static String read(File f) throws IOException {
        try (FileInputStream i = new FileInputStream(f)) { byte[] b = new byte[(int) f.length()]; int k = 0; while (k < b.length) { int r = i.read(b, k, b.length - k); if (r < 0) break; k += r; } return new String(b, 0, k, "UTF-8"); }
    }
    static long crc(File f) throws IOException {
        CRC32 c = new CRC32();
        try (InputStream i = new BufferedInputStream(new FileInputStream(f), 8192)) { byte[] b = new byte[4096]; int r; while ((r = i.read(b)) > 0) c.update(b, 0, r); }
        return c.getValue();
    }
}
