package com.example.paint;

import android.content.Context;
import android.graphics.*;
import android.util.AttributeSet;
import android.view.MotionEvent;
import android.view.View;
import java.util.ArrayList;

public class DrawView extends View {
    private final Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint text = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final ArrayList<Path> paths = new ArrayList<>();
    private Path cur;
    private Bitmap ball;
    private float ballX = 100, ballY = 100, vx = 9, vy = 7;
    public Listener listener;

    public interface Listener { void onStroke(int count); }

    public DrawView(Context c, AttributeSet a) {
        super(c, a);
        line.setColor(0xFFE91E63);
        line.setStyle(Paint.Style.STROKE);
        line.setStrokeWidth(10);
        line.setStrokeCap(Paint.Cap.ROUND);
        line.setStrokeJoin(Paint.Join.ROUND);
        fill.setColor(0xFF4CAF50);
        text.setColor(Color.DKGRAY);
        text.setTextSize(40);
        text.setTextAlign(Paint.Align.CENTER);
        ball = BitmapFactory.decodeResource(getResources(), R.drawable.ball);
    }

    private final java.util.HashMap<Path, Paint> paints = new java.util.HashMap<>();
    public void setColor(int c) { line.setColor(c); }
    public void setWidth(float w) { line.setStrokeWidth(w); }
    public void clear() { paths.clear(); invalidate(); if (listener != null) listener.onStroke(0); }

    @Override protected void onSizeChanged(int w, int h, int ow, int oh) {
        ballX = w / 2f; ballY = h / 2f;
    }

    @Override protected void onDraw(Canvas c) {
        c.drawColor(0xFFFFF8E1);
        int w = getWidth(), h = getHeight();
        fill.setColor(0xFFBBDEFB);
        c.drawRoundRect(new RectF(20, 20, w - 20, 120), 30, 30, fill);
        c.drawText("サイズ " + w + "×" + h, w / 2f, 85, text);
        fill.setColor(0xFF4CAF50);
        c.drawCircle(80, h - 80, 50, fill);
        c.save();
        c.rotate(30, w - 100, h - 100);
        fill.setColor(0xFFFF9800);
        c.drawRect(w - 150, h - 150, w - 50, h - 50, fill);
        c.restore();
        for (Path p : paths) c.drawPath(p, paints.get(p));
        if (ball != null) c.drawBitmap(ball, ballX - ball.getWidth() / 2f, ballY - ball.getHeight() / 2f, null);
        // ボールを動かす
        ballX += vx; ballY += vy;
        if (ballX < 48 || ballX > w - 48) vx = -vx;
        if (ballY < 140 || ballY > h - 48) vy = -vy;
        postInvalidateOnAnimation();
    }

    @Override public boolean onTouchEvent(MotionEvent e) {
        float x = e.getX(), y = e.getY();
        switch (e.getAction()) {
            case MotionEvent.ACTION_DOWN:
                cur = new Path(); cur.moveTo(x, y); paths.add(cur); paints.put(cur, new Paint(line)); break;
            case MotionEvent.ACTION_MOVE:
                if (cur != null) cur.lineTo(x, y); break;
            case MotionEvent.ACTION_UP:
                cur = null; if (listener != null) listener.onStroke(paths.size()); break;
        }
        invalidate();
        return true;
    }
}
