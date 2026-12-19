package androidx.appcompat.app;

import android.content.Context;
import android.content.DialogInterface;
import android.view.View;

/** DexVM 版の androidx の AlertDialog。中身は DexVM の android.app.AlertDialog（ページのダイアログ） */
public class AlertDialog extends android.app.AlertDialog {
    protected AlertDialog(Context c) { super(c); }
    protected AlertDialog(Context c, int theme) { super(c, theme); }
    protected AlertDialog(Context c, boolean cancelable, DialogInterface.OnCancelListener l) { super(c, cancelable, l); }

    public static class Builder extends android.app.AlertDialog.Builder {
        public Builder(Context c) { super(c); }
        public Builder(Context c, int theme) { super(c, theme); }
        @Override protected android.app.AlertDialog dexvmNew(Context c) { return new AlertDialog(c); }
        @Override public AlertDialog create() { return (AlertDialog) super.create(); }
        @Override public AlertDialog show() { AlertDialog d = create(); d.show(); return d; }
        @Override public Builder setTitle(CharSequence t) { super.setTitle(t); return this; }
        @Override public Builder setTitle(int id) { super.setTitle(id); return this; }
        @Override public Builder setMessage(CharSequence m) { super.setMessage(m); return this; }
        @Override public Builder setMessage(int id) { super.setMessage(id); return this; }
        @Override public Builder setIcon(int id) { super.setIcon(id); return this; }
        @Override public Builder setIcon(android.graphics.drawable.Drawable d) { super.setIcon(d); return this; }
        @Override public Builder setView(View v) { super.setView(v); return this; }
        @Override public Builder setView(int id) { super.setView(id); return this; }
        @Override public Builder setCustomTitle(View v) { super.setCustomTitle(v); return this; }
        @Override public Builder setPositiveButton(CharSequence t, DialogInterface.OnClickListener l) { super.setPositiveButton(t, l); return this; }
        @Override public Builder setPositiveButton(int id, DialogInterface.OnClickListener l) { super.setPositiveButton(id, l); return this; }
        @Override public Builder setNegativeButton(CharSequence t, DialogInterface.OnClickListener l) { super.setNegativeButton(t, l); return this; }
        @Override public Builder setNegativeButton(int id, DialogInterface.OnClickListener l) { super.setNegativeButton(id, l); return this; }
        @Override public Builder setNeutralButton(CharSequence t, DialogInterface.OnClickListener l) { super.setNeutralButton(t, l); return this; }
        @Override public Builder setNeutralButton(int id, DialogInterface.OnClickListener l) { super.setNeutralButton(id, l); return this; }
        @Override public Builder setItems(CharSequence[] it, DialogInterface.OnClickListener l) { super.setItems(it, l); return this; }
        @Override public Builder setItems(int id, DialogInterface.OnClickListener l) { super.setItems(id, l); return this; }
        @Override public Builder setSingleChoiceItems(CharSequence[] it, int sel, DialogInterface.OnClickListener l) { super.setSingleChoiceItems(it, sel, l); return this; }
        @Override public Builder setSingleChoiceItems(int id, int sel, DialogInterface.OnClickListener l) { super.setSingleChoiceItems(id, sel, l); return this; }
        @Override public Builder setMultiChoiceItems(CharSequence[] it, boolean[] ch, DialogInterface.OnMultiChoiceClickListener l) { super.setMultiChoiceItems(it, ch, l); return this; }
        @Override public Builder setMultiChoiceItems(int id, boolean[] ch, DialogInterface.OnMultiChoiceClickListener l) { super.setMultiChoiceItems(id, ch, l); return this; }
        @Override public Builder setAdapter(android.widget.ListAdapter a, DialogInterface.OnClickListener l) { super.setAdapter(a, l); return this; }
        @Override public Builder setCancelable(boolean b) { super.setCancelable(b); return this; }
        @Override public Builder setOnCancelListener(DialogInterface.OnCancelListener l) { super.setOnCancelListener(l); return this; }
        @Override public Builder setOnDismissListener(DialogInterface.OnDismissListener l) { super.setOnDismissListener(l); return this; }
    }
}
