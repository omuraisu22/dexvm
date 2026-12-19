package android.widget;

import android.content.Context;
import android.util.AttributeSet;
import android.view.View;

public class ListView extends AbsListView {
    public ListView(Context c) { super(c); }
    public ListView(Context c, AttributeSet a) { super(c, a); }
    public ListView(Context c, AttributeSet a, int s) { super(c, a); }
    public void setDivider(android.graphics.drawable.Drawable d) {}
    public void setDividerHeight(int h) {}
    public void addHeaderView(View v) { addView(v, 0); }
    public void addFooterView(View v) { addView(v); }
}
