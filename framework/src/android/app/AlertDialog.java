package android.app;

import android.content.Context;
import android.content.DialogInterface;
import android.view.LayoutInflater;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** よくある「題・文・ボタン」のダイアログ。部品は Java で組み立てる */
public class AlertDialog extends Dialog implements DialogInterface {
    public static final int THEME_HOLO_LIGHT = 3, THEME_DEVICE_DEFAULT_LIGHT = 5;
    CharSequence title, message;
    View view;
    CharSequence[] items;
    OnClickListener itemListener;
    int checkedItem = -2;           // -2 = ふつうの一覧、-1 以上 = 1 つ選ぶ一覧
    boolean[] checked;              // 何個でも選ぶ一覧
    OnMultiChoiceClickListener multiListener;
    final CharSequence[] btnText = new CharSequence[3];
    final OnClickListener[] btnListener = new OnClickListener[3];
    private final Button[] buttons = new Button[3];
    private TextView[] itemViews;
    private View built;

    protected AlertDialog(Context c) { super(c); }
    protected AlertDialog(Context c, int theme) { super(c); }
    protected AlertDialog(Context c, boolean cancelable, OnCancelListener l) { super(c, cancelable, l); }

    @Override public void setTitle(CharSequence t) { title = t; if (built != null) rebuild(); }
    public void setMessage(CharSequence m) { message = m; if (built != null) rebuild(); }
    public void setView(View v) { view = v; }
    public void setIcon(int id) {}
    public void setIcon(android.graphics.drawable.Drawable d) {}
    public void setButton(int which, CharSequence text, OnClickListener l) { btnText[-1 - which] = text; btnListener[-1 - which] = l; }
    public void setButton(int which, CharSequence text, android.os.Message m) { btnText[-1 - which] = text; }
    public Button getButton(int which) { dexvmRoot(); int i = -1 - which; return i >= 0 && i < 3 ? buttons[i] : null; }
    public android.widget.ListView getListView() { return null; }

    private void rebuild() { built = null; }

    @Override protected View dexvmRoot() {
        if (built != null) return built;
        Context c = getContext();
        LinearLayout box = new LinearLayout(c);
        box.setOrientation(LinearLayout.VERTICAL);
        if (title != null) {
            TextView t = new TextView(c);
            t.setText(title); t.setTextSize(20); t.setTextColor(0xDE000000);
            t.setPadding(48, 40, 48, message != null || items != null ? 16 : 24);
            box.addView(t);
        }
        if (message != null) {
            TextView m = new TextView(c);
            m.setText(message); m.setTextSize(16); m.setTextColor(0x8A000000);
            m.setPadding(48, title == null ? 40 : 8, 48, 24);
            box.addView(m);
        }
        if (items != null) {
            LinearLayout list = new LinearLayout(c);
            list.setOrientation(LinearLayout.VERTICAL);
            itemViews = new TextView[items.length];
            for (int i = 0; i < items.length; i++) {
                final int idx = i;
                TextView t = new TextView(c);
                t.setTextSize(16); t.setTextColor(0xDE000000);
                t.setPadding(48, 28, 48, 28);
                itemViews[i] = t;
                t.setOnClickListener(v -> onItem(idx));
                list.addView(t);
            }
            refreshItems();
            box.addView(list);
        }
        if (view != null) box.addView(view);
        if (btnText[0] != null || btnText[1] != null || btnText[2] != null) {
            LinearLayout row = new LinearLayout(c);
            row.setOrientation(LinearLayout.HORIZONTAL);
            row.setPadding(16, 8, 16, 8);
            row.setGravity(android.view.Gravity.END);
            // 並び: 中立 … 否定 肯定（Android と同じ）
            int[] order = {2, 1, 0};
            for (int k : order) {
                if (btnText[k] == null) continue;
                final int which = -1 - k;
                Button b = new Button(c);
                b.setText(btnText[k]);
                b.setTextColor(0xFF3F51B5);
                b.setBackgroundColor(0);
                b.setOnClickListener(v -> {
                    OnClickListener l = btnListener[-1 - which];
                    if (l != null) l.onClick(this, which);
                    dismiss();
                });
                buttons[k] = b;
                if (k == 2) {
                    row.addView(b);
                    View space = new View(c);
                    row.addView(space, new LinearLayout.LayoutParams(0, 1, 1f));
                } else row.addView(b);
            }
            box.addView(row);
        }
        return built = box;
    }

    private void refreshItems() {
        if (itemViews == null) return;
        for (int i = 0; i < items.length; i++) {
            String mark = checked != null ? (checked[i] ? "☑ " : "☐ ") : checkedItem >= -1 ? (checkedItem == i ? "◉ " : "○ ") : "";
            itemViews[i].setText(mark + items[i]);
        }
    }

    private void onItem(int i) {
        if (checked != null) {
            checked[i] = !checked[i];
            refreshItems();
            if (multiListener != null) multiListener.onClick(this, i, checked[i]);
        } else if (checkedItem >= -1) {
            checkedItem = i;
            refreshItems();
            if (itemListener != null) itemListener.onClick(this, i);
        } else {
            if (itemListener != null) itemListener.onClick(this, i);
            dismiss();
        }
    }

    public static class Builder {
        private final Context c;
        private CharSequence title, message;
        private View view;
        private CharSequence[] items;
        private OnClickListener itemListener;
        private int checkedItem = -2;
        private boolean[] checked;
        private OnMultiChoiceClickListener multi;
        private final CharSequence[] btnText = new CharSequence[3];
        private final OnClickListener[] btnListener = new OnClickListener[3];
        private boolean cancelable = true;
        private OnCancelListener onCancel;
        private OnDismissListener onDismiss;

        public Builder(Context c) { this.c = c; }
        public Builder(Context c, int theme) { this.c = c; }
        public Context getContext() { return c; }
        public Builder setTitle(CharSequence t) { title = t; return this; }
        public Builder setTitle(int id) { title = c.getString(id); return this; }
        public Builder setMessage(CharSequence m) { message = m; return this; }
        public Builder setMessage(int id) { message = c.getString(id); return this; }
        public Builder setIcon(int id) { return this; }
        public Builder setIcon(android.graphics.drawable.Drawable d) { return this; }
        public Builder setView(View v) { view = v; return this; }
        public Builder setView(int id) { view = LayoutInflater.from(c).inflate(id, null); return this; }
        public Builder setCustomTitle(View v) { return this; }
        public Builder setPositiveButton(CharSequence t, OnClickListener l) { btnText[0] = t; btnListener[0] = l; return this; }
        public Builder setPositiveButton(int id, OnClickListener l) { return setPositiveButton(c.getString(id), l); }
        public Builder setNegativeButton(CharSequence t, OnClickListener l) { btnText[1] = t; btnListener[1] = l; return this; }
        public Builder setNegativeButton(int id, OnClickListener l) { return setNegativeButton(c.getString(id), l); }
        public Builder setNeutralButton(CharSequence t, OnClickListener l) { btnText[2] = t; btnListener[2] = l; return this; }
        public Builder setNeutralButton(int id, OnClickListener l) { return setNeutralButton(c.getString(id), l); }
        public Builder setItems(CharSequence[] it, OnClickListener l) { items = it; itemListener = l; return this; }
        public Builder setItems(int id, OnClickListener l) { return setItems(c.getResources().getTextArray(id), l); }
        public Builder setSingleChoiceItems(CharSequence[] it, int sel, OnClickListener l) { items = it; checkedItem = sel; itemListener = l; return this; }
        public Builder setSingleChoiceItems(int id, int sel, OnClickListener l) { return setSingleChoiceItems(c.getResources().getTextArray(id), sel, l); }
        public Builder setMultiChoiceItems(CharSequence[] it, boolean[] ch, OnMultiChoiceClickListener l) {
            items = it; checked = ch != null ? ch : new boolean[it.length]; multi = l; return this;
        }
        public Builder setMultiChoiceItems(int id, boolean[] ch, OnMultiChoiceClickListener l) { return setMultiChoiceItems(c.getResources().getTextArray(id), ch, l); }
        public Builder setAdapter(android.widget.ListAdapter a, OnClickListener l) {
            CharSequence[] it = new CharSequence[a.getCount()];
            for (int i = 0; i < it.length; i++) it[i] = String.valueOf(a.getItem(i));
            return setItems(it, l);
        }
        public Builder setCancelable(boolean b) { cancelable = b; return this; }
        public Builder setOnCancelListener(OnCancelListener l) { onCancel = l; return this; }
        public Builder setOnDismissListener(OnDismissListener l) { onDismiss = l; return this; }
        /** 作るダイアログ（androidx の AlertDialog.Builder が自分の型に変える） */
        protected AlertDialog dexvmNew(Context c) { return new AlertDialog(c); }
        public AlertDialog create() {
            AlertDialog d = dexvmNew(c);
            d.title = title; d.message = message; d.view = view;
            d.items = items; d.itemListener = itemListener; d.checkedItem = checkedItem; d.checked = checked; d.multiListener = multi;
            for (int i = 0; i < 3; i++) { d.btnText[i] = btnText[i]; d.btnListener[i] = btnListener[i]; }
            d.setCancelable(cancelable);
            d.setOnCancelListener(onCancel);
            if (onDismiss != null) d.setOnDismissListener(onDismiss);
            return d;
        }
        public AlertDialog show() { AlertDialog d = create(); d.show(); return d; }
    }
}
