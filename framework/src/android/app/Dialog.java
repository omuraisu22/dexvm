package android.app;

import android.content.Context;
import android.content.DialogInterface;
import android.view.LayoutInflater;
import android.view.View;
import android.view.Window;
import android.widget.LinearLayout;
import android.widget.TextView;

/** ダイアログ。中身の部品を作って、Swift に「出して」と頼む（ページでは画面の上に重ねて出す） */
public class Dialog implements DialogInterface {
    protected final Context mContext;
    private View content;
    private CharSequence title;
    private boolean cancelable = true, outside = true, showing, created;
    private OnCancelListener onCancel;
    private OnDismissListener onDismiss;
    private OnShowListener onShow;
    private View root;
    private final Window window = new Window(null);

    public Dialog(Context c) { mContext = c; }
    public Dialog(Context c, int theme) { mContext = c; }
    protected Dialog(Context c, boolean cancelable, OnCancelListener l) { mContext = c; this.cancelable = cancelable; onCancel = l; }

    public final Context getContext() { return mContext; }
    protected void onCreate(android.os.Bundle b) {}
    protected void onStart() {}
    protected void onStop() {}
    public void setContentView(View v) { content = v; root = null; }
    public void setContentView(int id) { setContentView(LayoutInflater.from(mContext).inflate(id, null)); }
    public void setContentView(View v, android.view.ViewGroup.LayoutParams lp) { setContentView(v); }
    public <T extends View> T findViewById(int id) {
        if (!created) { created = true; onCreate(null); }
        return content == null ? null : (T) content.findViewById(id);
    }
    public void setTitle(CharSequence t) { title = t; }
    public void setTitle(int id) { title = mContext.getString(id); }
    public void setCancelable(boolean b) { cancelable = b; }
    public void setCanceledOnTouchOutside(boolean b) { outside = b; if (b) cancelable = true; }
    public void setOnCancelListener(OnCancelListener l) { onCancel = l; }
    public void setOnDismissListener(OnDismissListener l) { onDismiss = l; }
    public void setOnShowListener(OnShowListener l) { onShow = l; }
    public boolean isShowing() { return showing; }
    public Window getWindow() { return window; }
    public boolean requestWindowFeature(int f) { return true; }
    public void create() { if (!created) { created = true; onCreate(null); } }
    public void setOwnerActivity(Activity a) {}
    public final Activity getOwnerActivity() { return mContext instanceof Activity ? (Activity) mContext : null; }

    /** 出す部品の一番上（AlertDialog は自分で組み立てる） */
    protected View dexvmRoot() {
        if (root != null) return root;
        if (title == null) return root = content;
        LinearLayout box = new LinearLayout(mContext);
        box.setOrientation(LinearLayout.VERTICAL);
        TextView t = new TextView(mContext);
        t.setText(title); t.setTextSize(20); t.setTextColor(0xDE000000);
        t.setPadding(48, 40, 48, 16);
        box.addView(t);
        if (content != null) box.addView(content);
        return root = box;
    }

    public void show() {
        if (showing) return;
        if (!created) { created = true; onCreate(null); }
        onStart();
        showing = true;
        dexvm.Host.showDialog(this, dexvmRoot());
        if (onShow != null) onShow.onShow(this);
    }
    public void hide() { if (showing) { showing = false; dexvm.Host.hideDialog(this); } }
    public void dismiss() {
        if (!showing) return;
        showing = false;
        dexvm.Host.hideDialog(this);
        onStop();
        if (onDismiss != null) onDismiss.onDismiss(this);
    }
    public void cancel() {
        if (onCancel != null) onCancel.onCancel(this);
        dismiss();
    }
    public void onBackPressed() { if (cancelable) cancel(); }
    private OnKeyListener onKey;
    public void setOnKeyListener(OnKeyListener l) { onKey = l; }
    /** キー: 先に OnKeyListener、次に onKeyDown/onKeyUp（戻るキーは onBackPressed） */
    public boolean dispatchKeyEvent(android.view.KeyEvent e) {
        if (onKey != null && onKey.onKey(this, e.getKeyCode(), e)) return true;
        return e.getAction() == android.view.KeyEvent.ACTION_DOWN ? onKeyDown(e.getKeyCode(), e) : onKeyUp(e.getKeyCode(), e);
    }
    public boolean onKeyDown(int code, android.view.KeyEvent e) { return code == android.view.KeyEvent.KEYCODE_BACK; }
    public boolean onKeyUp(int code, android.view.KeyEvent e) {
        if (code == android.view.KeyEvent.KEYCODE_BACK) { onBackPressed(); return true; }
        return false;
    }
    public boolean onKeyLongPress(int code, android.view.KeyEvent e) { return false; }
    public boolean onTouchEvent(android.view.MotionEvent e) {
        if (cancelable && outside && showing && e.getAction() == android.view.MotionEvent.ACTION_UP) { cancel(); return true; }
        return false;
    }
    public boolean dispatchTouchEvent(android.view.MotionEvent e) { return onTouchEvent(e); }
    public void addContentView(View v, android.view.ViewGroup.LayoutParams lp) {
        if (content == null) { setContentView(v); return; }
        if (content instanceof android.view.ViewGroup) ((android.view.ViewGroup) content).addView(v, lp);
        root = null;
    }
    public android.os.Bundle onSaveInstanceState() {
        android.os.Bundle b = new android.os.Bundle();
        b.putBoolean("android:dialogShowing", showing);
        return b;
    }
    public void onRestoreInstanceState(android.os.Bundle b) { if (b != null && b.getBoolean("android:dialogShowing")) show(); }
    /** DexVM 用: 戻るボタン・外側を押した */
    public void dexvmBack() { onBackPressed(); }
    public void dexvmOutside() { if (cancelable && outside) cancel(); }
}
