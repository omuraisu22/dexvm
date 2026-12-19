package androidx.appcompat.widget;

import android.app.Activity;
import android.content.Context;
import android.util.AttributeSet;
import android.view.Menu;
import android.view.MenuItem;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.TextView;

/**
 * DexVM 版の Toolbar。setSupportActionBar で帯にしたときは、自分は隠れて、題名などをページ上の帯に出す。
 * 帯にしないときは、題名の文字だけを出す
 */
public class Toolbar extends FrameLayout {
    public interface OnMenuItemClickListener { boolean onMenuItemClick(MenuItem item); }

    private Activity act;
    private CharSequence title, subtitle;
    private TextView titleView;
    private View.OnClickListener navListener;
    private OnMenuItemClickListener menuListener;

    public Toolbar(Context c) { super(c); }
    public Toolbar(Context c, AttributeSet a) { super(c, a); }
    public Toolbar(Context c, AttributeSet a, int s) { super(c, a); }

    /** 帯として使う */
    public void attachTo(Activity a) {
        act = a;
        setVisibility(GONE);
        if (title != null) a.setTitle(title);
        if (subtitle != null && a.getActionBar() != null) a.getActionBar().setSubtitle(subtitle);
    }

    public void setTitle(CharSequence t) {
        title = t;
        if (act != null) { act.setTitle(t); return; }
        if (titleView == null) {
            titleView = new TextView(getContext());
            titleView.setTextSize(20);
            titleView.setPadding(32, 24, 32, 24);
            addView(titleView);
        }
        titleView.setText(t);
    }
    public void setTitle(int id) { setTitle(getContext().getString(id)); }
    public CharSequence getTitle() { return title; }
    public void setSubtitle(CharSequence t) {
        subtitle = t;
        if (act != null && act.getActionBar() != null) act.getActionBar().setSubtitle(t);
    }
    public void setSubtitle(int id) { setSubtitle(getContext().getString(id)); }
    public CharSequence getSubtitle() { return subtitle; }
    public void setTitleTextColor(int c) { if (titleView != null) titleView.setTextColor(c); }
    public void setSubtitleTextColor(int c) {}
    public void setNavigationIcon(int id) {}
    public void setNavigationIcon(android.graphics.drawable.Drawable d) {}
    public void setNavigationContentDescription(int id) {}
    public void setNavigationContentDescription(CharSequence s) {}
    public void setNavigationOnClickListener(View.OnClickListener l) { navListener = l; }
    public void setLogo(int id) {}
    public void setContentInsetsAbsolute(int a, int b) {}
    public void setElevation(float e) {}
    public void setPopupTheme(int id) {}
    public void inflateMenu(int id) {}
    public Menu getMenu() { return null; }
    public void setOnMenuItemClickListener(OnMenuItemClickListener l) { menuListener = l; }
    public void collapseActionView() {}
}
