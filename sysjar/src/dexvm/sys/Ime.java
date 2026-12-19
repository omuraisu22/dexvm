package dexvm.sys;

import android.view.KeyEvent;
import android.view.inputmethod.EditorInfo;
import com.android.internal.inputmethod.IRemoteInputConnection;
import com.android.internal.inputmethod.InputConnectionCommandHeader;

/**
 * キーボード（IME）の役。本物の Android では IME のアプリが IRemoteInputConnection を通して文字をアプリに渡す。
 * ここではページ（iPad のキーボード）が IME の代わりで、打った文字を同じ IRemoteInputConnection に渡す。
 * InputMethodManagerService.startInputOrWindowGainedFocus で口（ic）と EditorInfo を受け取り、
 * 窓が ime() を見せてほしい／隠してほしい（IWindowSession.updateRequestedVisibleTypes）時にページへ知らせる。
 */
public final class Ime {
    static IRemoteInputConnection ic;
    static EditorInfo editor;
    static boolean shown;
    /** 的の窓がキーボードを見せたがっているか（窓の requestedVisibleTypes の ime()） */
    static boolean wanted;

    /** ページにキーボードを出す・しまうように知らせる（K 出す 入力の種類 imeOptions） */
    static native void nativeShow(boolean show, int inputType, int imeOptions);

    static synchronized void start(IRemoteInputConnection c, EditorInfo ei) {
        ic = c; editor = ei;
        update(true);
    }

    /** 的の窓が見せたい・見せたくない（窓が変わった時もここ） */
    static synchronized void setWanted(boolean w) {
        wanted = w;
        update(false);
    }

    /** 出すのは「見せたい」かつ「文字の口がある」時。force は口が変わった時（種類が変わるかもしれないので知らせ直す） */
    static void update(boolean force) {
        boolean s = wanted && ic != null;
        if (s == shown && !(force && s)) return;
        shown = s;
        Sys.log(s ? "キーボードを出す" : "キーボードをしまう");
        nativeShow(s, editor != null ? editor.inputType : 0, editor != null ? editor.imeOptions : 0);
    }

    /** 今の口の番号（本物は IME 側が startInput の時にもらう。アプリ側の RemoteInputConnectionImpl が持っている） */
    static InputConnectionCommandHeader header() {
        int id = 0;
        try {
            java.lang.reflect.Field f = ic.getClass().getDeclaredField("mCurrentSessionId");
            f.setAccessible(true);
            id = ((java.util.concurrent.atomic.AtomicInteger) f.get(ic)).get();
        } catch (Throwable t) { }
        return new InputConnectionCommandHeader(id);
    }

    /**
     * ページから: 0 確定（text）、1 変換中（text）、2 変換を終える、3 消す（a 前の字数・b 後の字数）、4 決定・改行、5 キー（a キーの番号）、6 キーボードの高さ（a px）
     */
    public static synchronized void op(int op, String text, int a, int b) {
        // 6: キーボードが画面の下をふさいでいる高さ（px）。本物の IME の窓の大きさにあたる（口が無くても受ける）
        if (op == 6) { WindowManagerService.setImeHeight(a); return; }
        IRemoteInputConnection c = ic;
        if (c == null) return;
        try {
            InputConnectionCommandHeader h = header();
            switch (op) {
                case 0: c.commitText(h, text, 1); break;
                case 1: c.setComposingText(h, text, 1); break;
                case 2: c.finishComposingText(h); break;
                case 3: c.deleteSurroundingText(h, a, b); break;
                case 4: {
                    // 本物の LatinIME と同じ: 複数行で「動作なし」の時は改行、そうでなければ決まった動作
                    EditorInfo ei = editor;
                    int act = ei != null ? ei.imeOptions & EditorInfo.IME_MASK_ACTION : EditorInfo.IME_ACTION_UNSPECIFIED;
                    boolean multi = ei != null && (ei.inputType & android.text.InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0;
                    boolean noEnter = ei != null && (ei.imeOptions & EditorInfo.IME_FLAG_NO_ENTER_ACTION) != 0;
                    if (multi && !noEnter) { c.commitText(h, "\n", 1); break; }
                    if (act == EditorInfo.IME_ACTION_UNSPECIFIED || act == EditorInfo.IME_ACTION_NONE) {
                        key(c, h, KeyEvent.KEYCODE_ENTER);
                    } else c.performEditorAction(h, act);
                    break;
                }
                case 5: key(c, h, a); break;
            }
        } catch (Throwable t) {
            Sys.log("キーボードの文字を渡せません: " + t);
        }
    }

    /** 文字の欄の口があるか（無ければページの文字はキーとして窓に送る） */
    public static synchronized boolean hasConnection() { return ic != null; }

    static void key(IRemoteInputConnection c, InputConnectionCommandHeader h, int code) throws android.os.RemoteException {
        long now = android.os.SystemClock.uptimeMillis();
        int fl = KeyEvent.FLAG_SOFT_KEYBOARD | KeyEvent.FLAG_KEEP_TOUCH_MODE;
        c.sendKeyEvent(h, new KeyEvent(now, now, KeyEvent.ACTION_DOWN, code, 0, 0, -1, 0, fl));
        c.sendKeyEvent(h, new KeyEvent(now, now, KeyEvent.ACTION_UP, code, 0, 0, -1, 0, fl));
    }
}
