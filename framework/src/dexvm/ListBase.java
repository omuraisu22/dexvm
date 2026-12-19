package dexvm;

import android.content.Context;
import android.util.AttributeSet;
import android.view.ViewGroup;

/** 一覧（ListView など）の土台。実行時は Swift の部品が使われる（ここは書き方合わせ用） */
public abstract class ListBase extends ViewGroup {
    public ListBase(Context c) { super(c); }
    public ListBase(Context c, AttributeSet a) { super(c, a); }
    @Override protected void onLayout(boolean changed, int l, int t, int r, int b) {}
}
