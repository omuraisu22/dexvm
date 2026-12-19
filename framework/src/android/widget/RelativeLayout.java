package android.widget;

import android.content.Context;
import android.util.AttributeSet;
import android.view.View;
import android.view.ViewGroup;

/**
 * DexVM 版の RelativeLayout。本物と同じ考えで、子を「〜の下」「親の右」などの決まりで測って並べる。
 * 左から右の言語だけ（start = left, end = right）。baseline は上ぞろえで代わりにする
 */
public class RelativeLayout extends ViewGroup {
    public static final int TRUE = -1, LEFT_OF = 0, RIGHT_OF = 1, ABOVE = 2, BELOW = 3, ALIGN_BASELINE = 4, ALIGN_LEFT = 5, ALIGN_TOP = 6, ALIGN_RIGHT = 7, ALIGN_BOTTOM = 8,
        ALIGN_PARENT_LEFT = 9, ALIGN_PARENT_TOP = 10, ALIGN_PARENT_RIGHT = 11, ALIGN_PARENT_BOTTOM = 12, CENTER_IN_PARENT = 13, CENTER_HORIZONTAL = 14, CENTER_VERTICAL = 15,
        START_OF = 16, END_OF = 17, ALIGN_START = 18, ALIGN_END = 19, ALIGN_PARENT_START = 20, ALIGN_PARENT_END = 21;
    private static final int NS = Integer.MIN_VALUE;
    private static final int[] HRULES = { LEFT_OF, RIGHT_OF, ALIGN_LEFT, ALIGN_RIGHT };
    private static final int[] VRULES = { ABOVE, BELOW, ALIGN_BASELINE, ALIGN_TOP, ALIGN_BOTTOM };
    private int gravity = 0x800033;

    public RelativeLayout(Context c) { super(c); }
    public RelativeLayout(Context c, AttributeSet a) { super(c, a); }
    public RelativeLayout(Context c, AttributeSet a, int s) { super(c, a, s); }
    public RelativeLayout(Context c, AttributeSet a, int s, int r) { super(c, a, s, r); }

    public void setGravity(int g) { gravity = g; requestLayout(); }
    public int getGravity() { return gravity; }
    public void setHorizontalGravity(int g) {}
    public void setVerticalGravity(int g) {}
    public void setIgnoreGravity(int id) {}
    public boolean shouldDelayChildPressedState() { return false; }

    @Override public LayoutParams generateLayoutParams(AttributeSet a) { return new LayoutParams(getContext(), a); }
    @Override protected ViewGroup.LayoutParams generateDefaultLayoutParams() { return new LayoutParams(-2, -2); }
    @Override protected boolean checkLayoutParams(ViewGroup.LayoutParams p) { return p instanceof LayoutParams; }
    @Override protected ViewGroup.LayoutParams generateLayoutParams(ViewGroup.LayoutParams p) {
        if (p instanceof LayoutParams) return new LayoutParams((LayoutParams) p);
        if (p instanceof ViewGroup.MarginLayoutParams) return new LayoutParams((ViewGroup.MarginLayoutParams) p);
        return new LayoutParams(p);
    }

    private static LayoutParams lp(View v) {
        ViewGroup.LayoutParams p = v.getLayoutParams();
        if (p instanceof LayoutParams) return (LayoutParams) p;
        LayoutParams n = p == null ? new LayoutParams(-2, -2) : p instanceof ViewGroup.MarginLayoutParams ? new LayoutParams((ViewGroup.MarginLayoutParams) p) : new LayoutParams(p);
        v.setLayoutParams(n);
        return n;
    }

    /** 兄弟の中の id の部品。隠れて（GONE）いれば、その部品の同じ決まりの先をたどる（本物と同じ） */
    private View related(int[] rules, int rule) {
        int id = rules[rule];
        for (int guard = 0; id != 0 && guard < 16; guard++) {
            View v = null;
            for (int i = 0; i < getChildCount(); i++) { View c = getChildAt(i); if (c.getId() == id) { v = c; break; } }
            if (v == null) return null;
            if (v.getVisibility() != View.GONE) return v;
            id = lp(v).rules()[rule];
        }
        return null;
    }
    private LayoutParams relatedLp(int[] rules, int rule) {
        View v = related(rules, rule);
        if (v == null) return null;
        LayoutParams p = lp(v);
        return p.done ? p : null;
    }

    /** 決まりの先に並べた順にする */
    private View[] sorted(int[] deps) {
        int n = getChildCount();
        View[] out = new View[n];
        boolean[] used = new boolean[n];
        int k = 0;
        for (int round = 0; round < n + 1 && k < n; round++) {
            boolean progress = false;
            for (int i = 0; i < n; i++) {
                if (used[i]) continue;
                View c = getChildAt(i);
                int[] r = lp(c).rules();
                boolean ok = true;
                for (int d : deps) {
                    if (r[d] == 0) continue;
                    for (int j = 0; j < n; j++) if (!used[j] && j != i && getChildAt(j).getId() == r[d]) { ok = false; break; }
                    if (!ok) break;
                }
                if (ok) { out[k++] = c; used[i] = true; progress = true; }
            }
            if (!progress) { for (int i = 0; i < n; i++) if (!used[i]) { out[k++] = getChildAt(i); used[i] = true; } }
        }
        return out;
    }

    private static int childSpec(int start, int end, int size, int sm, int em, int sp, int ep, int mySize) {
        if (mySize < 0) {
            if (start != NS && end != NS) return MeasureSpec.makeMeasureSpec(Math.max(0, end - start), MeasureSpec.EXACTLY);
            if (size >= 0) return MeasureSpec.makeMeasureSpec(size, MeasureSpec.EXACTLY);
            return MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED);
        }
        int ts = start == NS ? sp + sm : start, te = end == NS ? mySize - ep - em : end;
        int max = te - ts;
        if (start != NS && end != NS) return MeasureSpec.makeMeasureSpec(Math.max(0, max), MeasureSpec.EXACTLY);
        if (size >= 0) return MeasureSpec.makeMeasureSpec(max >= 0 ? Math.min(max, size) : size, MeasureSpec.EXACTLY);
        if (size == -1) return MeasureSpec.makeMeasureSpec(Math.max(0, max), MeasureSpec.EXACTLY);
        return max >= 0 ? MeasureSpec.makeMeasureSpec(max, MeasureSpec.AT_MOST) : MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED);
    }

    @Override
    protected void onMeasure(int ws, int hs) {
        int wm = MeasureSpec.getMode(ws), hm = MeasureSpec.getMode(hs);
        int myW = wm != MeasureSpec.UNSPECIFIED ? MeasureSpec.getSize(ws) : -1;
        int myH = hm != MeasureSpec.UNSPECIFIED ? MeasureSpec.getSize(hs) : -1;
        int width = wm == MeasureSpec.EXACTLY ? myW : 0, height = hm == MeasureSpec.EXACTLY ? myH : 0;
        boolean wrapW = wm != MeasureSpec.EXACTLY, wrapH = hm != MeasureSpec.EXACTLY;
        int pl = getPaddingLeft(), pt = getPaddingTop(), pr = getPaddingRight(), pb = getPaddingBottom();
        int n = getChildCount();
        for (int i = 0; i < n; i++) lp(getChildAt(i)).done = false;
        boolean offH = false, offV = false;

        // 横
        for (View c : sorted(HRULES)) {
            if (c.getVisibility() == View.GONE) continue;
            LayoutParams p = lp(c);
            int[] r = p.rules();
            p.l = p.r = NS;
            LayoutParams a;
            if ((a = relatedLp(r, LEFT_OF)) != null) p.r = a.l - (a.leftMargin + p.rightMargin);
            else if (p.alignWithParent && r[LEFT_OF] != 0 && myW >= 0) p.r = myW - pr - p.rightMargin;
            if ((a = relatedLp(r, RIGHT_OF)) != null) p.l = a.r + a.rightMargin + p.leftMargin;
            else if (p.alignWithParent && r[RIGHT_OF] != 0) p.l = pl + p.leftMargin;
            if ((a = relatedLp(r, ALIGN_LEFT)) != null) p.l = a.l + p.leftMargin;
            else if (p.alignWithParent && r[ALIGN_LEFT] != 0) p.l = pl + p.leftMargin;
            if ((a = relatedLp(r, ALIGN_RIGHT)) != null) p.r = a.r - p.rightMargin;
            else if (p.alignWithParent && r[ALIGN_RIGHT] != 0 && myW >= 0) p.r = myW - pr - p.rightMargin;
            if (r[ALIGN_PARENT_LEFT] != 0) p.l = pl + p.leftMargin;
            if (r[ALIGN_PARENT_RIGHT] != 0 && myW >= 0) p.r = myW - pr - p.rightMargin;
            // 縦はまだ決まっていないので、だいたいで測る
            int cws = childSpec(p.l, p.r, p.width, p.leftMargin, p.rightMargin, pl, pr, myW);
            int chs;
            if (myH < 0) chs = p.height >= 0 ? MeasureSpec.makeMeasureSpec(p.height, MeasureSpec.EXACTLY) : MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED);
            else chs = MeasureSpec.makeMeasureSpec(Math.max(0, myH - pt - pb - p.topMargin - p.bottomMargin), p.height == -1 ? MeasureSpec.EXACTLY : MeasureSpec.AT_MOST);
            c.measure(cws, chs);
            int mw = c.getMeasuredWidth();
            if (p.l == NS && p.r != NS) p.l = p.r - mw;
            else if (p.l != NS && p.r == NS) p.r = p.l + mw;
            else if (p.l == NS) {
                if ((r[CENTER_IN_PARENT] != 0 || r[CENTER_HORIZONTAL] != 0)) {
                    if (!wrapW && myW >= 0) { p.l = (myW - mw) / 2; p.r = p.l + mw; }
                    else { p.l = pl + p.leftMargin; p.r = p.l + mw; }
                    offH = true;
                } else { p.l = pl + p.leftMargin; p.r = p.l + mw; }
            }
            if (r[ALIGN_PARENT_RIGHT] != 0) offH = true;
            p.done = true;
        }
        for (int i = 0; i < n; i++) lp(getChildAt(i)).vdone = false;

        // 縦
        for (View c : sorted(VRULES)) {
            if (c.getVisibility() == View.GONE) continue;
            LayoutParams p = lp(c);
            int[] r = p.rules();
            p.t = p.b = NS;
            LayoutParams a;
            if ((a = vRelated(r, ABOVE)) != null) p.b = a.t - (a.topMargin + p.bottomMargin);
            else if (p.alignWithParent && r[ABOVE] != 0 && myH >= 0) p.b = myH - pb - p.bottomMargin;
            if ((a = vRelated(r, BELOW)) != null) p.t = a.b + a.bottomMargin + p.topMargin;
            else if (p.alignWithParent && r[BELOW] != 0) p.t = pt + p.topMargin;
            if ((a = vRelated(r, ALIGN_TOP)) != null) p.t = a.t + p.topMargin;
            else if ((a = vRelated(r, ALIGN_BASELINE)) != null) p.t = a.t + p.topMargin;
            if ((a = vRelated(r, ALIGN_BOTTOM)) != null) p.b = a.b - p.bottomMargin;
            if (r[ALIGN_PARENT_TOP] != 0) p.t = pt + p.topMargin;
            if (r[ALIGN_PARENT_BOTTOM] != 0 && myH >= 0) p.b = myH - pb - p.bottomMargin;
            int cws = childSpec(p.l, p.r, p.width, p.leftMargin, p.rightMargin, pl, pr, myW);
            int chs = childSpec(p.t, p.b, p.height, p.topMargin, p.bottomMargin, pt, pb, myH);
            c.measure(cws, chs);
            int mh = c.getMeasuredHeight();
            if (p.t == NS && p.b != NS) p.t = p.b - mh;
            else if (p.t != NS && p.b == NS) p.b = p.t + mh;
            else if (p.t == NS) {
                if (r[CENTER_IN_PARENT] != 0 || r[CENTER_VERTICAL] != 0) {
                    if (!wrapH && myH >= 0) { p.t = (myH - mh) / 2; p.b = p.t + mh; }
                    else { p.t = pt + p.topMargin; p.b = p.t + mh; }
                    offV = true;
                } else { p.t = pt + p.topMargin; p.b = p.t + mh; }
            }
            if (r[ALIGN_PARENT_BOTTOM] != 0) offV = true;
            p.vdone = true;
            if (wrapW) width = Math.max(width, p.r + p.rightMargin);
            if (wrapH) height = Math.max(height, p.b + p.bottomMargin);
        }

        ViewGroup.LayoutParams me = getLayoutParams();
        if (wrapW) {
            width += pr;
            if (me != null && me.width >= 0) width = Math.max(width, me.width);
            width = Math.max(width, getMinimumWidth());
            width = resolveSize(width, ws);
            if (offH) for (int i = 0; i < n; i++) {
                View c = getChildAt(i);
                if (c.getVisibility() == View.GONE) continue;
                LayoutParams p = lp(c); int[] r = p.rules(); int mw = c.getMeasuredWidth();
                if (r[CENTER_IN_PARENT] != 0 || r[CENTER_HORIZONTAL] != 0) { p.l = (width - mw) / 2; p.r = p.l + mw; }
                else if (r[ALIGN_PARENT_RIGHT] != 0) { p.l = width - pr - p.rightMargin - mw; p.r = p.l + mw; }
            }
        }
        if (wrapH) {
            height += pb;
            if (me != null && me.height >= 0) height = Math.max(height, me.height);
            height = Math.max(height, getMinimumHeight());
            height = resolveSize(height, hs);
            if (offV) for (int i = 0; i < n; i++) {
                View c = getChildAt(i);
                if (c.getVisibility() == View.GONE) continue;
                LayoutParams p = lp(c); int[] r = p.rules(); int mh = c.getMeasuredHeight();
                if (r[CENTER_IN_PARENT] != 0 || r[CENTER_VERTICAL] != 0) { p.t = (height - mh) / 2; p.b = p.t + mh; }
                else if (r[ALIGN_PARENT_BOTTOM] != 0) { p.t = height - pb - p.bottomMargin - mh; p.b = p.t + mh; }
            }
        }
        setMeasuredDimension(width, height);
    }

    private LayoutParams vRelated(int[] rules, int rule) {
        View v = related(rules, rule);
        if (v == null) return null;
        LayoutParams p = lp(v);
        return p.vdone ? p : null;
    }

    @Override
    protected void onLayout(boolean changed, int l, int t, int r, int b) {
        for (int i = 0; i < getChildCount(); i++) {
            View c = getChildAt(i);
            if (c.getVisibility() == View.GONE) continue;
            LayoutParams p = lp(c);
            c.layout(p.l, p.t, p.r, p.b);
        }
    }

    public static class LayoutParams extends ViewGroup.MarginLayoutParams {
        private static final String[] NAMES = { "layout_toLeftOf", "layout_toRightOf", "layout_above", "layout_below", "layout_alignBaseline",
            "layout_alignLeft", "layout_alignTop", "layout_alignRight", "layout_alignBottom", "layout_alignParentLeft", "layout_alignParentTop",
            "layout_alignParentRight", "layout_alignParentBottom", "layout_centerInParent", "layout_centerHorizontal", "layout_centerVertical",
            "layout_toStartOf", "layout_toEndOf", "layout_alignStart", "layout_alignEnd", "layout_alignParentStart", "layout_alignParentEnd" };
        private final int[] rules = new int[22];
        private final int[] resolved = new int[22];
        public boolean alignWithParent;
        int l, t, r, b;
        boolean done, vdone;

        public LayoutParams(Context c, AttributeSet a) {
            super(c, a);
            if (a == null) return;
            for (int i = 0; i < 22; i++) {
                int ref = a.getAttributeResourceValue(null, NAMES[i], 0);
                if (ref != 0) rules[i] = ref;
                else if (a.getAttributeBooleanValue(null, NAMES[i], false)) rules[i] = TRUE;
            }
            alignWithParent = a.getAttributeBooleanValue(null, "layout_alignWithParentIfMissing", false);
        }
        public LayoutParams(int w, int h) { super(w, h); }
        public LayoutParams(ViewGroup.LayoutParams s) { super(s); }
        public LayoutParams(ViewGroup.MarginLayoutParams s) { super(s); }
        public LayoutParams(LayoutParams s) { super(s); System.arraycopy(s.rules, 0, rules, 0, 22); alignWithParent = s.alignWithParent; }
        public void addRule(int verb) { rules[verb] = TRUE; }
        public void addRule(int verb, int subject) { rules[verb] = subject; }
        public void removeRule(int verb) { rules[verb] = 0; }
        public int getRule(int verb) { return rules[verb]; }
        public int[] getRules() { return rules; }
        public int[] getRules(int dir) { return rules(); }
        public void resolveLayoutDirection(int d) {}
        /** start・end を left・right に直した決まり */
        int[] rules() {
            System.arraycopy(rules, 0, resolved, 0, 22);
            if (rules[START_OF] != 0) resolved[LEFT_OF] = rules[START_OF];
            if (rules[END_OF] != 0) resolved[RIGHT_OF] = rules[END_OF];
            if (rules[ALIGN_START] != 0) resolved[ALIGN_LEFT] = rules[ALIGN_START];
            if (rules[ALIGN_END] != 0) resolved[ALIGN_RIGHT] = rules[ALIGN_END];
            if (rules[ALIGN_PARENT_START] != 0) resolved[ALIGN_PARENT_LEFT] = rules[ALIGN_PARENT_START];
            if (rules[ALIGN_PARENT_END] != 0) resolved[ALIGN_PARENT_RIGHT] = rules[ALIGN_PARENT_END];
            return resolved;
        }
    }
}
