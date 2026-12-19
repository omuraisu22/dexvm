package dexvm.sys;

/** にせのシステムの土台（Swift とのつなぎ） */
public final class Sys {
    private Sys() {}
    /** クラスを作る（抽象クラスでも作れる。書いていないメソッドは VM が空の答えを返す） */
    public static native Object make(String className);
    /** ログ（[sys] で出る） */
    public static native void log(String msg);
    /** 起動するアプリの情報（ページや dexrun が決める）: key = package・apk・activity・label */
    public static native String app(String key);
    /** 端末の .kcm（/system/usr/keychars/…）を読んで KeyCharacterMap にする */
    /** 暗号の強さの乱数で埋める */
    public static native void randomBytes(byte[] out);
    public static native android.view.KeyCharacterMap loadKeyCharacterMap(String path);
    /** この接続（ソケットの番号）を https の暗号つきにする。暗号は iPad がする（RealNet.swift） */
    /** 動画・音: ページの media.js への頼み（番号は media.js の DexMediaHost.call と同じ） */
    public static native int media(int op, int id, byte[] b, int off, int len, long a, int x);
    /** Surface → 層の番号（動画を描く先）。無ければ 0 */
    public static native int surfaceLayer(android.view.Surface s);
    public static native void tlsUpgrade(java.io.FileDescriptor fd, String host) throws java.io.IOException;
    /** tlsUpgrade のあと: iPad が確かめた相手の証明書（DER、葉から順に）。古い iPad のアプリでは長さ 0 */
    public static native byte[][] tlsPeerChain(java.io.FileDescriptor fd);
    /** SSLEngine（Java の TLS）から: 相手の証明書の鎖（DER、葉から）を iPad に確かめてもらう。host が null なら名前は照合しない。
     *  返事は iPad が確かめた鎖（ルートまで）。だめなら IOException */
    public static native byte[][] tlsVerify(String host, byte[][] chain) throws java.io.IOException;
    /** アプリの「プロセス」の出来事を VM に知らせる（System.exit・killProcess の時に、ひらき直すかどうかを決めるため）。
     *  kind 1 = アプリが自分の Activity を開くよう頼んだ（what = パッケージ/クラス）・2 = アプリが落ちた（受け止められなかった例外）・
     *  3 = 頼まれた Activity がこのプロセスで前に出た（もう開き直すものは無い）・
     *  4 = 別のプロセス（android:process）に置かれた Activity を開いた（what = プロセスの名前）・5 = その Activity が終わった */
    public static native void procNote(int kind, String what);
}
