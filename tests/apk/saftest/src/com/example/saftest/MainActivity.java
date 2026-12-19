package com.example.saftest;

import android.app.Activity;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.provider.DocumentsContract;
import android.util.Log;
import java.io.InputStream;
import java.io.OutputStream;

public class MainActivity extends Activity {
    static void L(String s) { Log.i("R", "SAF " + s); }
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Intent t = new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE);
        L("resolve tree " + (t.resolveActivity(getPackageManager()) != null));
        try { startActivityForResult(t, 7); L("started tree"); } catch (Throwable e) { L("start FAIL " + e); }
    }
    @Override protected void onPause() { super.onPause(); L("onPause"); }
    @Override protected void onResume() { super.onResume(); L("onResume"); }
    @Override protected void onActivityResult(int req, int code, Intent data) {
        L("result " + req + " " + code + " " + (data != null ? data.getData() : null));
        try {
            if (req == 7 && code == RESULT_OK) tree(data.getData());
            if (req == 8 && code == RESULT_OK) created(data.getData());
        } catch (Throwable e) { L("FAIL " + e); Log.e("R", "x", e); }
    }
    void tree(Uri tree) throws Exception {
        getContentResolver().takePersistableUriPermission(tree, Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
        L("persisted " + getContentResolver().getPersistedUriPermissions().size());
        L("checkUri " + (checkCallingOrSelfUriPermission(tree, Intent.FLAG_GRANT_WRITE_URI_PERMISSION) == 0));
        Uri dir = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree));
        Cursor c = getContentResolver().query(dir, new String[]{DocumentsContract.Document.COLUMN_MIME_TYPE, DocumentsContract.Document.COLUMN_FLAGS}, null, null, null);
        c.moveToFirst(); L("dir " + c.getString(0) + " flags " + c.getInt(1)); c.close();
        Uri f = DocumentsContract.createDocument(getContentResolver(), dir, "video/mp4", "test video.mp4");
        L("created " + f);
        OutputStream o = getContentResolver().openOutputStream(f, "rw");
        o.write("hello saf".getBytes()); o.close();
        InputStream in = getContentResolver().openInputStream(f);
        byte[] buf = new byte[64]; int n = in.read(buf); in.close();
        L("read " + new String(buf, 0, n));
        Uri kids = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree));
        Cursor k = getContentResolver().query(kids, new String[]{DocumentsContract.Document.COLUMN_DISPLAY_NAME, DocumentsContract.Document.COLUMN_SIZE}, null, null, null);
        while (k.moveToNext()) L("child " + k.getString(0) + " " + k.getLong(1));
        k.close();
        L("file " + new java.io.File("/storage/emulated/0/Download/test video.mp4").length());
        Intent cr = new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("audio/mp4").putExtra(Intent.EXTRA_TITLE, "song.m4a");
        startActivityForResult(cr, 8);
    }
    void created(Uri u) throws Exception {
        OutputStream o = getContentResolver().openOutputStream(u);
        o.write(new byte[1000]); o.close();
        Cursor c = getContentResolver().query(u, null, null, null, null);
        c.moveToFirst(); L("created2 " + c.getString(c.getColumnIndex("_display_name")) + " " + c.getLong(c.getColumnIndex("_size"))); c.close();
        android.os.ParcelFileDescriptor pfd = getContentResolver().openFileDescriptor(u, "rw");
        java.io.FileOutputStream fo = new java.io.FileOutputStream(pfd.getFileDescriptor());
        java.nio.channels.FileChannel ch = fo.getChannel();
        L("ch size " + ch.size() + " pos " + ch.position());
        ch.position(500);
        ch.write(java.nio.ByteBuffer.wrap("XYZ".getBytes()));
        L("ch pos " + ch.position() + " size " + ch.size());
        ch.truncate(503);
        java.io.FileInputStream fi = new java.io.FileInputStream(pfd.getFileDescriptor());
        java.nio.channels.FileChannel rc = fi.getChannel();
        rc.position(500);
        java.nio.ByteBuffer bb = java.nio.ByteBuffer.allocate(8);
        int n = rc.read(bb);
        L("ch read " + n + " " + new String(bb.array(), 0, Math.max(n, 0)) + " size " + rc.size());
        pfd.close();
        L("done");
    }
}
