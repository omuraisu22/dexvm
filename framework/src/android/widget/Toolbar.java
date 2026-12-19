package android.widget;

import android.content.Context;
import android.graphics.drawable.Drawable;
import android.util.AttributeSet;
import android.view.Menu;
import android.view.MenuItem;
import android.view.View;
import android.view.ViewGroup;
import android.text.TextUtils;

/**
 * 題名の帯（android.widget.Toolbar）。本物と同じく、左に戻るボタン（ナビ）、続けて題名と副題（上下 2 段）、
 * そのあとにアプリが入れた部品を横に並べる。メニューは右に、文字のボタンとして並べる
 */
public class Toolbar extends ViewGroup {
    public interface OnMenuItemClickListener { boolean onMenuItemClick(MenuItem item); }

    public static class LayoutParams extends android.app.ActionBar.LayoutParams {
        public LayoutParams(Context c, AttributeSet a) { super(c, a); }
        public LayoutParams(int w, int h) { super(w, h); }
        public LayoutParams(int w, int h, int g) { super(w, h, g); }
        public LayoutParams(int g) { super(g); }
        public LayoutParams(LayoutParams o) { super(o); }
        public LayoutParams(android.app.ActionBar.LayoutParams o) { super(o); }
        public LayoutParams(ViewGroup.MarginLayoutParams o) { super(o); }
        public LayoutParams(ViewGroup.LayoutParams o) { super(o); }
    }

    private ImageButton nav;
    private ImageView logo;
    private TextView title, subtitle;
    private CharSequence titleText, subtitleText, navDesc;
    private int titleColor = 0xff000000, subtitleColor = 0x8a000000;
    private dexvm.MenuImpl menu;
    private LinearLayout menuView;
    private OnMenuItemClickListener menuListener;
    private boolean refreshPosted;
    private int insetStart = -1, insetEnd = -1, contentStart = 0, contentEnd = 0;
    private int gravity = 0x800013;

    public Toolbar(Context c) { super(c); }
    public Toolbar(Context c, AttributeSet a) { super(c, a); readAttrs(a); }
    public Toolbar(Context c, AttributeSet a, int s) { super(c, a, s); readAttrs(a); }
    public Toolbar(Context c, AttributeSet a, int s, int r) { super(c, a, s, r); readAttrs(a); }
    private static final String NS = "http://schemas.android.com/apk/res/android";
    /** XML の android:title・subtitle・titleTextColor・navigationIcon */
    private void readAttrs(AttributeSet a) {
        if (a == null) return;
        CharSequence t = text(a, "title"), st = text(a, "subtitle");
        int tc = a.getAttributeIntValue(NS, "titleTextColor", 0);
        if (tc != 0) titleColor = tc;
        int sc = a.getAttributeIntValue(NS, "subtitleTextColor", 0);
        if (sc != 0) subtitleColor = sc;
        if (t != null) setTitle(t);
        if (st != null) setSubtitle(st);
        int nav = a.getAttributeResourceValue(NS, "navigationIcon", 0);
        if (nav != 0) setNavigationIcon(nav);
    }
    private CharSequence text(AttributeSet a, String name) {
        int r = a.getAttributeResourceValue(NS, name, 0);
        if (r != 0) return getContext().getText(r);
        return a.getAttributeValue(NS, name);
    }

    private int dp(int v) { return Math.round(v * getContext().getResources().getDisplayMetrics().density); }
    private int start() { return insetStart >= 0 ? insetStart : dp(16); }

    // ---- 題名 ----
    public CharSequence getTitle() { return titleText; }
    public void setTitle(int id) { setTitle(getContext().getText(id)); }
    public void setTitle(CharSequence t) {
        titleText = t;
        if (t != null && t.length() > 0) {
            if (title == null) {
                title = new TextView(getContext());
                title.setSingleLine(true);
                title.setEllipsize(TextUtils.TruncateAt.END);
                title.setTextSize(20);
                title.setTextColor(titleColor);
                addSystemView(title);
            }
            title.setText(t);
            title.setVisibility(VISIBLE);
        } else if (title != null) title.setVisibility(GONE);
        requestLayout();
    }
    public CharSequence getSubtitle() { return subtitleText; }
    public void setSubtitle(int id) { setSubtitle(getContext().getText(id)); }
    public void setSubtitle(CharSequence t) {
        subtitleText = t;
        if (t != null && t.length() > 0) {
            if (subtitle == null) {
                subtitle = new TextView(getContext());
                subtitle.setSingleLine(true);
                subtitle.setEllipsize(TextUtils.TruncateAt.END);
                subtitle.setTextSize(14);
                subtitle.setTextColor(subtitleColor);
                addSystemView(subtitle);
            }
            subtitle.setText(t);
            subtitle.setVisibility(VISIBLE);
        } else if (subtitle != null) subtitle.setVisibility(GONE);
        requestLayout();
    }
    public void setTitleTextColor(int c) { titleColor = c; if (title != null) title.setTextColor(c); }
    public void setTitleTextColor(android.content.res.ColorStateList c) { setTitleTextColor(c.getDefaultColor()); }
    public void setSubtitleTextColor(int c) { subtitleColor = c; if (subtitle != null) subtitle.setTextColor(c); }
    public void setSubtitleTextColor(android.content.res.ColorStateList c) { setSubtitleTextColor(c.getDefaultColor()); }
    public void setTitleTextAppearance(Context c, int res) {}
    public void setSubtitleTextAppearance(Context c, int res) {}
    public void setTitleMargin(int s, int t, int e, int b) {}
    public void setTitleMarginStart(int m) {}
    public void setTitleMarginEnd(int m) {}
    public void setTitleMarginTop(int m) {}
    public void setTitleMarginBottom(int m) {}

    // ---- ナビ（≡・←）とロゴ ----
    private void ensureNav() {
        if (nav != null) return;
        nav = new ImageButton(getContext());
        nav.setContentDescription(navDesc);
        addSystemView(nav);
    }
    public void setNavigationIcon(int res) { setNavigationIcon(res == 0 ? null : getContext().getDrawable(res)); }
    public void setNavigationIcon(Drawable d) {
        if (d != null) { ensureNav(); nav.setImageDrawable(d); nav.setVisibility(VISIBLE); }
        else if (nav != null) nav.setVisibility(GONE);
        requestLayout();
    }
    public Drawable getNavigationIcon() { return nav == null ? null : nav.getDrawable(); }
    public void setNavigationOnClickListener(View.OnClickListener l) { ensureNav(); nav.setOnClickListener(l); }
    public void setNavigationContentDescription(int res) { setNavigationContentDescription(res == 0 ? null : getContext().getText(res)); }
    public void setNavigationContentDescription(CharSequence d) { navDesc = d; if (nav != null) nav.setContentDescription(d); }
    public CharSequence getNavigationContentDescription() { return navDesc; }
    public void setLogo(int res) { setLogo(res == 0 ? null : getContext().getDrawable(res)); }
    public void setLogo(Drawable d) {
        if (d != null) {
            if (logo == null) { logo = new ImageView(getContext()); addSystemView(logo); }
            logo.setImageDrawable(d); logo.setVisibility(VISIBLE);
        } else if (logo != null) logo.setVisibility(GONE);
        requestLayout();
    }
    public Drawable getLogo() { return logo == null ? null : logo.getDrawable(); }
    public void setLogoDescription(int res) {}
    public void setLogoDescription(CharSequence d) {}
    public Drawable getOverflowIcon() { return null; }
    public void setOverflowIcon(Drawable d) {}

    // ---- メニュー ----
    public Menu getMenu() {
        if (menu == null) menu = new dexvm.MenuImpl(getContext());
        // 項目を足したり変えたりしたら、あとで右のボタンを作り直す
        if (!refreshPosted) { refreshPosted = true; post(new Runnable() { public void run() { refreshPosted = false; refreshMenu(); } }); }
        return menu;
    }
    public void inflateMenu(int res) {
        new android.view.MenuInflater(getContext()).inflate(res, getMenu());
        refreshMenu();
    }
    public void setOnMenuItemClickListener(OnMenuItemClickListener l) { menuListener = l; }
    public boolean showOverflowMenu() { return false; }
    public boolean hideOverflowMenu() { return false; }
    public boolean isOverflowMenuShowing() { return false; }
    public void dismissPopupMenus() {}
    public boolean hasExpandedActionView() { return false; }
    public void collapseActionView() {}
    /** メニューの項目を、右の文字（またはアイコン）のボタンにする */
    private void refreshMenu() {
        if (menu == null) return;
        if (menuView == null) { menuView = new LinearLayout(getContext()); menuView.setOrientation(LinearLayout.HORIZONTAL); addSystemView(menuView); }
        menuView.removeAllViews();
        for (int i = 0; i < menu.size(); i++) {
            final MenuItem it = menu.getItem(i);
            if (!it.isVisible()) continue;
            View b;
            if (it.getIcon() != null) { ImageButton ib = new ImageButton(getContext()); ib.setImageDrawable(it.getIcon()); ib.setContentDescription(it.getTitle()); b = ib; }
            else { TextView tv = new TextView(getContext()); tv.setText(it.getTitle()); tv.setTextColor(titleColor); tv.setPadding(dp(12), 0, dp(12), 0); tv.setGravity(0x10); b = tv; }
            b.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { if (menuListener != null) menuListener.onMenuItemClick(it); } });
            menuView.addView(b, new LinearLayout.LayoutParams(-2, -1));
        }
        requestLayout();
    }

    // ---- 余白 ----
    public void setContentInsetsRelative(int s, int e) { insetStart = s; insetEnd = e; requestLayout(); }
    public void setContentInsetsAbsolute(int l, int r) { setContentInsetsRelative(l, r); }
    public int getContentInsetStart() { return start(); }
    public int getContentInsetEnd() { return insetEnd < 0 ? 0 : insetEnd; }
    public int getContentInsetLeft() { return getContentInsetStart(); }
    public int getContentInsetRight() { return getContentInsetEnd(); }
    public void setContentInsetStartWithNavigation(int i) { contentStart = i; }
    public void setContentInsetEndWithActions(int i) { contentEnd = i; }
    public int getContentInsetStartWithNavigation() { return contentStart; }
    public int getContentInsetEndWithActions() { return contentEnd; }
    public int getCurrentContentInsetStart() { return getContentInsetStart(); }
    public int getCurrentContentInsetEnd() { return getContentInsetEnd(); }
    public int getCurrentContentInsetLeft() { return getContentInsetStart(); }
    public int getCurrentContentInsetRight() { return getContentInsetEnd(); }
    public void setPopupTheme(int t) {}
    public int getPopupTheme() { return 0; }
    public void setCollapseIcon(Drawable d) {}
    public void setCollapseIcon(int r) {}
    public void setCollapseContentDescription(CharSequence d) {}

    private void addSystemView(View v) { addView(v, new LayoutParams(-2, -2, 0x13)); }
    private boolean sys(View v) { return v == nav || v == logo || v == title || v == subtitle || v == menuView; }

    // ---- 測る・並べる ----
    @Override protected void onMeasure(int ws, int hs) {
        int minH = getSuggestedMinimumHeight() > 0 ? getSuggestedMinimumHeight() : dp(56);
        int hMode = MeasureSpec.getMode(hs), hSize = MeasureSpec.getSize(hs);
        int barH = hMode == MeasureSpec.EXACTLY ? hSize : minH;
        int childH = MeasureSpec.makeMeasureSpec(barH, MeasureSpec.AT_MOST);
        int used = 0, tallest = 0;
        for (View v : new View[] { nav, logo, menuView }) {
            if (v == null || v.getVisibility() == GONE) continue;
            int w = v == nav ? dp(56) : v == logo ? dp(48) : 0;
            int wsC = w > 0 ? MeasureSpec.makeMeasureSpec(w, MeasureSpec.EXACTLY) : MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED);
            v.measure(wsC, v == menuView ? MeasureSpec.makeMeasureSpec(barH, MeasureSpec.EXACTLY) : childH);
            used += v.getMeasuredWidth(); tallest = Math.max(tallest, v.getMeasuredHeight());
        }
        if (nav == null || nav.getVisibility() == GONE) used += start();
        int total = MeasureSpec.getMode(ws) == MeasureSpec.UNSPECIFIED ? Integer.MAX_VALUE / 4 : MeasureSpec.getSize(ws);
        int room = Math.max(0, total - used - getPaddingLeft() - getPaddingRight());
        // アプリが入れた部品
        for (int i = 0; i < getChildCount(); i++) {
            View v = getChildAt(i);
            if (sys(v) || v.getVisibility() == GONE) continue;
            ViewGroup.LayoutParams p = v.getLayoutParams();
            int m = p instanceof MarginLayoutParams ? ((MarginLayoutParams) p).leftMargin + ((MarginLayoutParams) p).rightMargin : 0;
            v.measure(getChildMeasureSpec(MeasureSpec.makeMeasureSpec(room, MeasureSpec.AT_MOST), m, p.width), getChildMeasureSpec(MeasureSpec.makeMeasureSpec(barH, MeasureSpec.AT_MOST), 0, p.height));
            room = Math.max(0, room - v.getMeasuredWidth() - m);
            tallest = Math.max(tallest, v.getMeasuredHeight());
        }
        int tw = 0, th = 0;
        for (TextView t : new TextView[] { title, subtitle }) {
            if (t == null || t.getVisibility() == GONE) continue;
            t.measure(MeasureSpec.makeMeasureSpec(room, MeasureSpec.AT_MOST), MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED));
            tw = Math.max(tw, t.getMeasuredWidth()); th += t.getMeasuredHeight();
        }
        tallest = Math.max(tallest, th);
        int w = resolveSize(total == Integer.MAX_VALUE / 4 ? used + tw : total, ws);
        int h = hMode == MeasureSpec.EXACTLY ? hSize : Math.max(minH, tallest + getPaddingTop() + getPaddingBottom());
        if (hMode == MeasureSpec.AT_MOST) h = Math.min(h, hSize);
        setMeasuredDimension(w, h);
    }

    @Override protected void onLayout(boolean changed, int l, int t, int r, int b) {
        int h = b - t, left = getPaddingLeft(), right = r - l - getPaddingRight();
        if (nav != null && nav.getVisibility() != GONE) left = put(nav, left, h);
        else left += start();
        if (logo != null && logo.getVisibility() != GONE) left = put(logo, left, h);
        if (menuView != null && menuView.getVisibility() != GONE) {
            int w = menuView.getMeasuredWidth();
            menuView.layout(right - w, 0, right, h);
            right -= w;
        }
        // 題名と副題（上下 2 段、まん中）
        int th = 0;
        for (TextView x : new TextView[] { title, subtitle }) if (x != null && x.getVisibility() != GONE) th += x.getMeasuredHeight();
        int y = (h - th) / 2, maxTw = 0;
        for (TextView x : new TextView[] { title, subtitle }) {
            if (x == null || x.getVisibility() == GONE) continue;
            int w = Math.min(x.getMeasuredWidth(), Math.max(0, right - left));
            x.layout(left, y, left + w, y + x.getMeasuredHeight());
            y += x.getMeasuredHeight(); maxTw = Math.max(maxTw, w);
        }
        if (maxTw > 0) left += maxTw + dp(16);
        // アプリが入れた部品（gravity が右なら右から）
        for (int i = 0; i < getChildCount(); i++) {
            View v = getChildAt(i);
            if (sys(v) || v.getVisibility() == GONE) continue;
            ViewGroup.LayoutParams p = v.getLayoutParams();
            int g = p instanceof android.app.ActionBar.LayoutParams ? ((android.app.ActionBar.LayoutParams) p).gravity : 0;
            int ml = p instanceof MarginLayoutParams ? ((MarginLayoutParams) p).leftMargin : 0, mr = p instanceof MarginLayoutParams ? ((MarginLayoutParams) p).rightMargin : 0;
            int w = v.getMeasuredWidth(), vh = v.getMeasuredHeight();
            int vg = g & 0x70, top = vg == 0x30 ? 0 : vg == 0x50 ? h - vh : (h - vh) / 2;
            int hg = g & 0x07;
            boolean end = hg == 0x05 || (g & 0x800005) == 0x800005;
            if (end) { v.layout(right - mr - w, top, right - mr, top + vh); right -= w + ml + mr; }
            else if (hg == 0x01) { int x = (r - l - w) / 2; v.layout(x, top, x + w, top + vh); }
            else { v.layout(left + ml, top, left + ml + w, top + vh); left += ml + w + mr; }
        }
    }
    private int put(View v, int left, int h) {
        int w = v.getMeasuredWidth(), vh = v.getMeasuredHeight(), top = (h - vh) / 2;
        v.layout(left, top, left + w, top + vh);
        return left + w;
    }

    @Override public LayoutParams generateLayoutParams(AttributeSet a) { return new LayoutParams(getContext(), a); }
    @Override protected LayoutParams generateDefaultLayoutParams() { return new LayoutParams(-2, -2); }
    @Override protected boolean checkLayoutParams(ViewGroup.LayoutParams p) { return p instanceof LayoutParams; }
    @Override protected LayoutParams generateLayoutParams(ViewGroup.LayoutParams p) {
        if (p instanceof LayoutParams) return new LayoutParams((LayoutParams) p);
        if (p instanceof android.app.ActionBar.LayoutParams) return new LayoutParams((android.app.ActionBar.LayoutParams) p);
        if (p instanceof MarginLayoutParams) return new LayoutParams((MarginLayoutParams) p);
        return new LayoutParams(p);
    }
}
