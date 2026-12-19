package dexvm.sys;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.IBinder;
import android.provider.DocumentsContract;
import java.io.File;

/**
 * 本物の「ファイル」アプリ（DocumentsUI）の代わり。DexVM には選ぶ画面がまだ無いので、
 * 保存先を聞かれたら端末の中の Download フォルダ（/storage/emulated/0/Download）を選んだことにして、すぐ結果を返す。
 */
final class DocPicker {
    static final String DOWNLOAD = "Download";

    static boolean handles(Intent intent) {
        if (intent == null || intent.getAction() == null) return false;
        if (intent.getComponent() != null && !"com.android.documentsui".equals(intent.getComponent().getPackageName())) return false;
        String a = intent.getAction();
        return a.equals(Intent.ACTION_OPEN_DOCUMENT_TREE) || a.equals(Intent.ACTION_CREATE_DOCUMENT)
            || a.equals(Intent.ACTION_OPEN_DOCUMENT) || a.equals(Intent.ACTION_GET_CONTENT);
    }

    static void start(Intent intent, IBinder resultTo, String resultWho, int requestCode) {
        String a = intent.getAction();
        int code = Activity.RESULT_CANCELED;
        Intent data = null;
        File dl = new File(DocsProvider.ROOT, DOWNLOAD);
        dl.mkdirs();
        int grant = Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION;
        try {
            if (a.equals(Intent.ACTION_OPEN_DOCUMENT_TREE)) {
                Uri u = DocumentsContract.buildTreeDocumentUri(DocsProvider.AUTHORITY, DocsProvider.idFor(dl));
                data = new Intent().setData(u).addFlags(grant);
                code = Activity.RESULT_OK;
                Sys.log("保存先のフォルダを聞かれたので、DexVM の中の " + dl + " を選びました");
            } else if (a.equals(Intent.ACTION_CREATE_DOCUMENT)) {
                String name = intent.getStringExtra(Intent.EXTRA_TITLE);
                File f = DocsProvider.unique(dl, name == null || name.isEmpty() ? "無題" : name.replace('/', '_'));
                if (!f.createNewFile()) throw new java.io.IOException("作れません: " + f);
                Uri u = DocumentsContract.buildDocumentUri(DocsProvider.AUTHORITY, DocsProvider.idFor(f));
                data = new Intent().setData(u).addFlags(grant);
                code = Activity.RESULT_OK;
                Sys.log("保存するファイルを聞かれたので、DexVM の中の " + f + " にしました");
            } else {
                Sys.log("開くファイルを選ぶ画面は DexVM にまだ無いので、選ばなかったことにしました: " + intent);
            }
        } catch (Exception e) {
            Sys.log("保存先を用意できませんでした: " + e);
            code = Activity.RESULT_CANCELED; data = null;
        }
        if (resultTo != null && requestCode >= 0) ActivityClientController.deliverResult(resultTo, resultWho, requestCode, code, data);
    }
}
