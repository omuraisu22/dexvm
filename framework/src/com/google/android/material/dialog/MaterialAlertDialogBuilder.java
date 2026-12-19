package com.google.android.material.dialog;

import android.content.Context;
import android.content.DialogInterface;
import android.view.View;

/** DexVM 版: ふつうの（androidx の）AlertDialog.Builder と同じ */
public class MaterialAlertDialogBuilder extends androidx.appcompat.app.AlertDialog.Builder {
    public MaterialAlertDialogBuilder(Context c) { super(c); }
    public MaterialAlertDialogBuilder(Context c, int theme) { super(c, theme); }
        @Override public MaterialAlertDialogBuilder setTitle(CharSequence t) { super.setTitle(t); return this; }
        @Override public MaterialAlertDialogBuilder setTitle(int id) { super.setTitle(id); return this; }
        @Override public MaterialAlertDialogBuilder setMessage(CharSequence m) { super.setMessage(m); return this; }
        @Override public MaterialAlertDialogBuilder setMessage(int id) { super.setMessage(id); return this; }
        @Override public MaterialAlertDialogBuilder setIcon(int id) { super.setIcon(id); return this; }
        @Override public MaterialAlertDialogBuilder setIcon(android.graphics.drawable.Drawable d) { super.setIcon(d); return this; }
        @Override public MaterialAlertDialogBuilder setView(View v) { super.setView(v); return this; }
        @Override public MaterialAlertDialogBuilder setView(int id) { super.setView(id); return this; }
        @Override public MaterialAlertDialogBuilder setCustomTitle(View v) { super.setCustomTitle(v); return this; }
        @Override public MaterialAlertDialogBuilder setPositiveButton(CharSequence t, DialogInterface.OnClickListener l) { super.setPositiveButton(t, l); return this; }
        @Override public MaterialAlertDialogBuilder setPositiveButton(int id, DialogInterface.OnClickListener l) { super.setPositiveButton(id, l); return this; }
        @Override public MaterialAlertDialogBuilder setNegativeButton(CharSequence t, DialogInterface.OnClickListener l) { super.setNegativeButton(t, l); return this; }
        @Override public MaterialAlertDialogBuilder setNegativeButton(int id, DialogInterface.OnClickListener l) { super.setNegativeButton(id, l); return this; }
        @Override public MaterialAlertDialogBuilder setNeutralButton(CharSequence t, DialogInterface.OnClickListener l) { super.setNeutralButton(t, l); return this; }
        @Override public MaterialAlertDialogBuilder setNeutralButton(int id, DialogInterface.OnClickListener l) { super.setNeutralButton(id, l); return this; }
        @Override public MaterialAlertDialogBuilder setItems(CharSequence[] it, DialogInterface.OnClickListener l) { super.setItems(it, l); return this; }
        @Override public MaterialAlertDialogBuilder setItems(int id, DialogInterface.OnClickListener l) { super.setItems(id, l); return this; }
        @Override public MaterialAlertDialogBuilder setSingleChoiceItems(CharSequence[] it, int sel, DialogInterface.OnClickListener l) { super.setSingleChoiceItems(it, sel, l); return this; }
        @Override public MaterialAlertDialogBuilder setSingleChoiceItems(int id, int sel, DialogInterface.OnClickListener l) { super.setSingleChoiceItems(id, sel, l); return this; }
        @Override public MaterialAlertDialogBuilder setMultiChoiceItems(CharSequence[] it, boolean[] ch, DialogInterface.OnMultiChoiceClickListener l) { super.setMultiChoiceItems(it, ch, l); return this; }
        @Override public MaterialAlertDialogBuilder setMultiChoiceItems(int id, boolean[] ch, DialogInterface.OnMultiChoiceClickListener l) { super.setMultiChoiceItems(id, ch, l); return this; }
        @Override public MaterialAlertDialogBuilder setAdapter(android.widget.ListAdapter a, DialogInterface.OnClickListener l) { super.setAdapter(a, l); return this; }
        @Override public MaterialAlertDialogBuilder setCancelable(boolean b) { super.setCancelable(b); return this; }
        @Override public MaterialAlertDialogBuilder setOnCancelListener(DialogInterface.OnCancelListener l) { super.setOnCancelListener(l); return this; }
        @Override public MaterialAlertDialogBuilder setOnDismissListener(DialogInterface.OnDismissListener l) { super.setOnDismissListener(l); return this; }
    public MaterialAlertDialogBuilder setBackground(android.graphics.drawable.Drawable d) { return this; }
}
