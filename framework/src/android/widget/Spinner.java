package android.widget;

import android.content.Context;
import android.content.DialogInterface;
import android.content.res.Resources;
import android.graphics.drawable.Drawable;
import android.util.AttributeSet;
import android.view.Gravity;
import android.view.View;

/**
 * 本物の Spinner と同じ: 選んだ項目を見せ、押すと選ぶ窓を出す。
 * DexVM では窓はいつも MODE_DIALOG（本物のダイアログ式。項目の文字は adapter の getItem の文字）
 */
public class Spinner extends AbsSpinner implements DialogInterface.OnClickListener {
    public static final int MODE_DIALOG = 0, MODE_DROPDOWN = 1;
    private static final int MODE_THEME = -1;
    private final int mode;
    private CharSequence prompt;
    private int dropDownWidth = -2, hOffset, vOffset, gravity = Gravity.CENTER;
    private Drawable popupBg;
    private android.app.AlertDialog dialog;

    public Spinner(Context c) { this(c, (AttributeSet) null); }
    public Spinner(Context c, int mode) { this(c, null, 0, mode); }
    public Spinner(Context c, AttributeSet a) { this(c, a, 0); }
    public Spinner(Context c, AttributeSet a, int s) { this(c, a, s, MODE_THEME); }
    public Spinner(Context c, AttributeSet a, int s, int mode) { this(c, a, s, 0, mode); }
    public Spinner(Context c, AttributeSet a, int s, int r, int mode) { this(c, a, s, r, mode, null); }
    public Spinner(Context c, AttributeSet a, int s, int r, int mode, Resources.Theme t) {
        super(c, a, s, r);
        this.mode = mode == MODE_THEME ? MODE_DROPDOWN : mode;
        setClickable(true);
        setOnClickListener(v -> performClick());
    }

    @Override public boolean performClick() {
        if (adapter == null || adapter.getCount() == 0 || (dialog != null && dialog.isShowing())) return true;
        int n = adapter.getCount();
        CharSequence[] labels = new CharSequence[n];
        for (int i = 0; i < n; i++) { Object o = adapter.getItem(i); labels[i] = o instanceof CharSequence ? (CharSequence) o : String.valueOf(o); }
        android.app.AlertDialog.Builder b = new android.app.AlertDialog.Builder(getContext());
        if (prompt != null) b.setTitle(prompt);
        dialog = b.setSingleChoiceItems(labels, getSelectedItemPosition(), this).create();
        dialog.show();
        return true;
    }
    @Override public void onClick(DialogInterface d, int which) {
        setSelection(which);
        d.dismiss();
        dialog = null;
    }

    public int getMode() { return mode; }
    public void setPrompt(CharSequence p) { prompt = p; }
    public void setPromptId(int id) { setPrompt(getContext().getText(id)); }
    public CharSequence getPrompt() { return prompt; }
    public void setDropDownWidth(int w) { dropDownWidth = w; }
    public int getDropDownWidth() { return dropDownWidth; }
    public void setDropDownHorizontalOffset(int x) { hOffset = x; }
    public int getDropDownHorizontalOffset() { return hOffset; }
    public void setDropDownVerticalOffset(int y) { vOffset = y; }
    public int getDropDownVerticalOffset() { return vOffset; }
    public void setGravity(int g) { gravity = g; }
    public int getGravity() { return gravity; }
    public void setPopupBackgroundDrawable(Drawable d) { popupBg = d; }
    public void setPopupBackgroundResource(int id) { setPopupBackgroundDrawable(getContext().getDrawable(id)); }
    public Drawable getPopupBackground() { return popupBg; }
    public Context getPopupContext() { return getContext(); }
    @Override public void setOnItemClickListener(OnItemClickListener l) {
        throw new RuntimeException("setOnItemClickListener cannot be used with a spinner.");
    }
}
