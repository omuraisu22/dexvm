package com.google.android.material.snackbar;

import android.view.View;
import android.widget.Toast;

/** DexVM 版: 下に出るお知らせ。今は Toast で出す（ボタン（setAction）は、出したあと押されたことにはしない） */
public class Snackbar {
    public static final int LENGTH_INDEFINITE = -2, LENGTH_SHORT = -1, LENGTH_LONG = 0;
    private final View view;
    private CharSequence text;
    private int duration;
    private Snackbar(View v, CharSequence t, int d) { view = v; text = t; duration = d; }
    public static Snackbar make(View v, CharSequence t, int d) { return new Snackbar(v, t, d); }
    public static Snackbar make(View v, int id, int d) { return new Snackbar(v, v.getContext().getString(id), d); }
    public static Snackbar make(android.content.Context c, View v, CharSequence t, int d) { return new Snackbar(v, t, d); }
    public Snackbar setText(CharSequence t) { text = t; return this; }
    public Snackbar setText(int id) { text = view.getContext().getString(id); return this; }
    public Snackbar setDuration(int d) { duration = d; return this; }
    public int getDuration() { return duration; }
    public Snackbar setAction(CharSequence t, View.OnClickListener l) { return this; }
    public Snackbar setAction(int id, View.OnClickListener l) { return this; }
    public Snackbar setActionTextColor(int c) { return this; }
    public Snackbar setTextColor(int c) { return this; }
    public Snackbar setBackgroundTint(int c) { return this; }
    public Snackbar setAnchorView(View v) { return this; }
    public Snackbar setAnchorView(int id) { return this; }
    public Snackbar addCallback(Object cb) { return this; }
    public View getView() { return view; }
    public void show() { Toast.makeText(view.getContext(), text, duration == LENGTH_LONG ? Toast.LENGTH_LONG : Toast.LENGTH_SHORT).show(); }
    public void dismiss() {}
    public boolean isShown() { return false; }
}
