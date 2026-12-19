package dexvm;

/** Swift（DexVM 本体）にお願いする窓口。中身は Swift 側で作る */
public final class Host {
    private Host() {}
    /** 保存しておいた文字を読む（無ければ null） */
    public static native String load(String name);
    /** SVG の絵の印の色を、全部 color にする（tint） */
    public static native String tintSpec(String code, int color);
    /** r を「別のスレッド t の上」として動かす（t が null なら裏の仕事用のスレッド）。Thread.currentThread() がそれを返す */
    public static native void runAs(Thread t, Runnable r);
    /** r を delay ミリ秒あとに動かす（Handler の土台）・取り消す */
    public static native void post(Runnable r, long delay);
    public static native void cancel(Runnable r);
    /** 文字を保存する（ページがアプリのフォルダに書く） */
    public static native void save(String name, String data);
    /** ダイアログを出す・消す */
    public static native void showDialog(Object dialog, android.view.View root);
    public static native void hideDialog(Object dialog);
    /** メニューの XML（res/menu）を読む。1 行 = 1 項目（id TAB 題 TAB 画像の印 TAB showAsAction TAB 順番 TAB checkable TAB checked TAB visible TAB enabled TAB group） */
    public static native String[] menuXml(int id);
    /** リソースの画像の印（無ければ null） */
    public static native String drawableSpec(int id);
    /** インターネット（dexvm.net.Net を参照）。204 なら null。うまくいかなければ例外 */
    public static native byte[] net(String req, byte[] body) throws java.io.IOException;
    /** Socket の中身（SocketImpl） */
    public static native Object socketImpl(java.net.Socket s);
    /** 題名の帯（0 題名 1 戻る矢印 2 出す・隠す 3 副題） */
    public static native void bar(Object activity, int what, String arg);
    /** XML に書いた hint（無ければ null） */
    public static native String hint(android.view.View v);
    /** ページの部品に CSS のクラスを付ける（Material の見た目など） */
    public static native void cls(android.view.View v, String name);
    /** テーマの色（0 = colorPrimary、1 = colorAccent/colorSecondary）。無ければ 0 */
    public static native int themeColor(Object activity, int which);
    /** その部品が見えるところまでスクロールする */
    public static native void scrollTo(android.view.View v);
    /** 安全な乱数で埋める */
    public static native void randomBytes(byte[] b);
    /** APK の中のファイル（無ければ null） */
    public static native byte[] apkFile(String name);
    /** APK の中で dir（/ で終わる）のすぐ下にある名前 */
    public static native String[] apkList(String dir);
    public static native String packageName();
    public static native String manifestAttr(String tag, String name, String attr);
    /** XML の中身（kind 0 = リソース番号の XML、1 = 覚えた要素 1 つ） */
    public static native Object[] xmlData(int kind, int id);
    /** style（0 ならいまのテーマ）の中の attr。out = [型, 中身, リソース番号, 単位, 見つかった]。文字なら返す */
    public static native String resolveAttr(int style, int attr, int[] out);
    /** リソース番号の値（resolveAttr と同じ形） */
    public static native String resValue(int id, int[] out);
    public static native int themeId();
    /** Activity の画面の一番上の部品を決める（Window.setContentView から） */
    public static native void setRoot(Object activity, android.view.View root);
    public static native android.util.DisplayMetrics displayMetrics();
    public static native String[] manifestNames(String tag);
    public static native String[] manifestMeta(String tag, String name);
    public static native String resName(int id);
    public static native int resId(String name);
    /** obtainStyledAttributes で使うテーマを決める。前のテーマを返す */
    public static native int setResolveTheme(int theme);
    /**
     * 動画・音（MediaCodec・AudioTrack）: ページの WebCodecs・Web Audio に頼む。
     * buf[off..off+len] をページに渡し、ページが書いた中身を同じ所に戻す。返事は数（意味は op ごと）
     */
    public static native int media(int op, int id, byte[] buf, int off, int len, long a, int b);
    /** View のページでの番号 */
    public static native int viewId(android.view.View v);
}
