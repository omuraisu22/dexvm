package com.example.lay;

import android.content.Context;
import android.util.AttributeSet;
import android.view.View;
import android.view.ViewGroup;

/** 子を左から並べ、入らなければ次の行へ（自分で onMeasure・onLayout を書いた部品） */
public class FlowLayout extends ViewGroup {
    public int rows;
    public FlowLayout(Context c, AttributeSet a) { super(c, a); }

    public static class LayoutParams extends ViewGroup.MarginLayoutParams {
        public int row;
        public LayoutParams(Context c, AttributeSet a) { super(c, a); }
        public LayoutParams(int w, int h) { super(w, h); }
        public LayoutParams(ViewGroup.LayoutParams p) { super(p); }
    }
    @Override public LayoutParams generateLayoutParams(AttributeSet a) { return new LayoutParams(getContext(), a); }
    @Override protected LayoutParams generateDefaultLayoutParams() { return new LayoutParams(-2, -2); }
    @Override protected boolean checkLayoutParams(ViewGroup.LayoutParams p) { return p instanceof LayoutParams; }
    @Override protected LayoutParams generateLayoutParams(ViewGroup.LayoutParams p) { return new LayoutParams(p); }

    @Override protected void onMeasure(int ws, int hs) {
        int max = MeasureSpec.getSize(ws) - getPaddingLeft() - getPaddingRight();
        int x = 0, y = 0, rowH = 0, widest = 0;
        rows = getChildCount() > 0 ? 1 : 0;
        for (int i = 0; i < getChildCount(); i++) {
            View c = getChildAt(i);
            if (c.getVisibility() == GONE) continue;
            measureChildWithMargins(c, ws, 0, hs, 0);
            LayoutParams lp = (LayoutParams) c.getLayoutParams();
            int cw = c.getMeasuredWidth() + lp.leftMargin + lp.rightMargin;
            int ch = c.getMeasuredHeight() + lp.topMargin + lp.bottomMargin;
            if (x > 0 && x + cw > max) { x = 0; y += rowH; rowH = 0; rows++; }
            lp.row = rows;
            x += cw; rowH = Math.max(rowH, ch); widest = Math.max(widest, x);
        }
        int h = y + rowH + getPaddingTop() + getPaddingBottom();
        setMeasuredDimension(resolveSize(widest + getPaddingLeft() + getPaddingRight(), ws), resolveSize(h, hs));
    }

    @Override protected void onLayout(boolean changed, int l, int t, int r, int b) {
        int max = r - l - getPaddingLeft() - getPaddingRight();
        int x = 0, y = 0, rowH = 0;
        for (int i = 0; i < getChildCount(); i++) {
            View c = getChildAt(i);
            if (c.getVisibility() == GONE) continue;
            LayoutParams lp = (LayoutParams) c.getLayoutParams();
            int cw = c.getMeasuredWidth() + lp.leftMargin + lp.rightMargin;
            int ch = c.getMeasuredHeight() + lp.topMargin + lp.bottomMargin;
            if (x > 0 && x + cw > max) { x = 0; y += rowH; rowH = 0; }
            int cl = getPaddingLeft() + x + lp.leftMargin, ct = getPaddingTop() + y + lp.topMargin;
            c.layout(cl, ct, cl + c.getMeasuredWidth(), ct + c.getMeasuredHeight());
            x += cw; rowH = Math.max(rowH, ch);
        }
    }
}
