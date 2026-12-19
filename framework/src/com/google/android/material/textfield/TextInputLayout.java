package com.google.android.material.textfield;

import android.content.Context;
import android.util.AttributeSet;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

/** DexVM 版: 縦に「入力欄」と「エラー・説明の文字」を並べる。hint は入力欄に渡す */
public class TextInputLayout extends LinearLayout {
    private EditText edit;
    private TextView msg;
    private CharSequence hint, error, helper;

    public TextInputLayout(Context c) { super(c); setOrientation(VERTICAL); }
    public TextInputLayout(Context c, AttributeSet a) { super(c, a); setOrientation(VERTICAL); hint = dexvm.Host.hint(this); }
    public TextInputLayout(Context c, AttributeSet a, int s) { this(c, a); }

    @Override protected void onFinishInflate() {
        super.onFinishInflate();
        if (hint == null) hint = dexvm.Host.hint(this);
        for (int i = 0; i < getChildCount(); i++) {
            View v = getChildAt(i);
            if (v instanceof EditText && edit == null) { edit = (EditText) v; if (hint != null && dexvm.Host.hint(edit) == null) edit.setHint(hint); }
            else if (v instanceof android.widget.FrameLayout) {
                android.widget.FrameLayout f = (android.widget.FrameLayout) v;
                for (int j = 0; j < f.getChildCount(); j++) if (f.getChildAt(j) instanceof EditText && edit == null) edit = (EditText) f.getChildAt(j);
            }
        }
    }
    @Override public void addView(View v, int index, android.view.ViewGroup.LayoutParams lp) {
        super.addView(v, index, lp);
        if (v instanceof EditText && edit == null) { edit = (EditText) v; if (hint != null) edit.setHint(hint); }
    }
    private TextView msg() {
        if (msg == null) { msg = new TextView(getContext()); msg.setTextSize(12); msg.setPadding(8, 4, 8, 0); addView(msg); }
        return msg;
    }
    private void showMsg() {
        CharSequence t = error != null ? error : helper;
        if (t == null) { if (msg != null) msg.setVisibility(GONE); return; }
        TextView m = msg(); m.setVisibility(VISIBLE); m.setText(t);
        m.setTextColor(error != null ? 0xffb00020 : 0x99000000);
    }
    public EditText getEditText() { return edit; }
    public void setHint(CharSequence h) { hint = h; if (edit != null) edit.setHint(h); }
    public void setHint(int id) { setHint(getContext().getString(id)); }
    public CharSequence getHint() { return hint; }
    public void setError(CharSequence e) { error = e; showMsg(); }
    public CharSequence getError() { return error; }
    public void setErrorEnabled(boolean b) { if (!b) setError(null); }
    public boolean isErrorEnabled() { return error != null; }
    public void setHelperText(CharSequence t) { helper = t; showMsg(); }
    public void setHelperTextEnabled(boolean b) { if (!b) setHelperText(null); }
    public CharSequence getHelperText() { return helper; }
    public void setCounterEnabled(boolean b) {}
    public void setCounterMaxLength(int n) {}
    public void setEndIconMode(int m) {}
    public void setStartIconDrawable(int id) {}
    public void setEndIconDrawable(int id) {}
    public void setEndIconOnClickListener(View.OnClickListener l) {}
    public void setPrefixText(CharSequence t) {}
    public void setSuffixText(CharSequence t) {}
    public void setPlaceholderText(CharSequence t) { if (edit != null) edit.setHint(t); }
    public void setBoxStrokeColor(int c) {}
    public void setHintEnabled(boolean b) {}
    public void setHintAnimationEnabled(boolean b) {}
}
