package com.example.memo;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.text.TextUtils;
import android.widget.EditText;

public class EditActivity extends Activity {
    private int id;
    private EditText text;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.activity_edit);
        Memos memos = new Memos(this);
        id = getIntent().getIntExtra("id", -1);
        text = (EditText) findViewById(R.id.text);
        if (id >= 0) text.setText(memos.text(id)); else setTitle("新しいメモ");
        findViewById(R.id.delete).setEnabled(id >= 0);
        findViewById(R.id.save).setOnClickListener(v -> {
            String s = text.getText().toString();
            if (TextUtils.isEmpty(s.trim())) { done("からっぽなので保存しませんでした"); return; }
            memos.save(id, s);
            done("保存しました");
        });
        findViewById(R.id.delete).setOnClickListener(v -> {
            memos.delete(id);
            done("削除しました");
        });
    }

    private void done(String msg) {
        setResult(RESULT_OK, new Intent().putExtra("msg", msg));
        finish();
    }
}
