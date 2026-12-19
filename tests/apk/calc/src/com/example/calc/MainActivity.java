package com.example.calc;

import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

public class MainActivity extends Activity implements View.OnClickListener {
    private TextView display, counter;
    private EditText name;
    private int presses = 0;
    private long acc = 0, cur = 0;
    private char op = 0;
    private boolean fresh = true;

    private static final String[][] KEYS = {
        {"7", "8", "9", "÷"},
        {"4", "5", "6", "×"},
        {"1", "2", "3", "−"},
        {"C", "0", "=", "+"},
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);
        display = (TextView) findViewById(R.id.display);
        counter = (TextView) findViewById(R.id.counter);
        name = (EditText) findViewById(R.id.name);
        LinearLayout keys = (LinearLayout) findViewById(R.id.keys);
        // ボタンはコードで作る（LinearLayout を入れ子にする）
        for (String[] row : KEYS) {
            LinearLayout line = new LinearLayout(this);
            line.setOrientation(LinearLayout.HORIZONTAL);
            for (String k : row) {
                Button b = new Button(this);
                b.setText(k);
                b.setTextSize(24);
                if ("÷×−+=".contains(k)) {
                    b.setBackgroundColor(getResources().getColor(R.color.op));
                    b.setTextColor(Color.WHITE);
                }
                b.setOnClickListener(this);
                line.addView(b, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
            }
            keys.addView(line);
        }
        Log.i("Calc", "onCreate おわり");
    }

    @Override
    public void onClick(View v) {
        presses++;
        counter.setText(getString(R.string.count_label) + ": " + presses);
        String k = ((Button) v).getText().toString();
        char c = k.charAt(0);
        if (c >= '0' && c <= '9') {
            cur = fresh ? (c - '0') : cur * 10 + (c - '0');
            fresh = false;
            display.setText(String.valueOf(cur));
        } else if (c == 'C') {
            acc = 0; cur = 0; op = 0; fresh = true;
            display.setText("0");
        } else {
            if (op != 0 && !fresh) cur = apply(acc, cur, op);
            if (c == '=') { op = 0; acc = 0; }
            else { op = c; acc = cur; }
            display.setText(String.valueOf(cur));
            fresh = true;
        }
    }

    private long apply(long a, long b, char o) {
        switch (o) {
            case '+': return a + b;
            case '−': return a - b;
            case '×': return a * b;
            case '÷':
                if (b == 0) { Toast.makeText(this, "0 では割れません", Toast.LENGTH_SHORT).show(); return 0; }
                return a / b;
        }
        return b;
    }

    public void onGreet(View v) {
        String n = name.getText().toString().trim();
        if (n.isEmpty()) n = "ななしさん";
        Toast.makeText(this, "こんにちは、" + n + "！", Toast.LENGTH_LONG).show();
        ((TextView) findViewById(R.id.title)).setText("ようこそ " + n + " さん");
        ((TextView) findViewById(R.id.title)).setTextColor(Color.rgb(0, 150, 136));
    }
}
