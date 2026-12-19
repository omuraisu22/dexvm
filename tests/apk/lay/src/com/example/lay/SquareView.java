package com.example.lay;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.util.AttributeSet;
import android.view.View;

/** 高さを幅と同じにする（自分で onMeasure を書いた部品）。丸を描く */
public class SquareView extends View {
    private final Paint p = new Paint();
    public int sizes;
    public SquareView(Context c, AttributeSet a) { super(c, a); p.setColor(0xFF3F51B5); p.setAntiAlias(true); }
    @Override protected void onMeasure(int ws, int hs) {
        int w = MeasureSpec.getSize(ws);
        setMeasuredDimension(w, w);
    }
    @Override protected void onSizeChanged(int w, int h, int ow, int oh) { sizes++; }
    @Override protected void onDraw(Canvas c) {
        c.drawCircle(getWidth() / 2f, getHeight() / 2f, Math.min(getWidth(), getHeight()) / 2f - 4, p);
    }
}
