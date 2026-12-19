package com.example.memo;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.widget.ArrayAdapter;
import android.widget.ListView;
import android.widget.TextView;
import android.widget.Toast;
import java.util.ArrayList;
import java.util.List;

public class MainActivity extends Activity {
    static final int REQ_EDIT = 1;
    private Memos memos;
    private final List<Integer> ids = new ArrayList<>();
    private ArrayAdapter<String> adapter;
    private TextView count;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.activity_main);
        memos = new Memos(this);
        count = (TextView) findViewById(R.id.count);
        ListView list = (ListView) findViewById(R.id.list);
        adapter = new ArrayAdapter<>(this, android.R.layout.simple_list_item_1, new ArrayList<String>());
        list.setAdapter(adapter);
        list.setEmptyView(findViewById(R.id.empty));
        list.setOnItemClickListener((parent, view, pos, id) -> open(ids.get(pos)));
        list.setOnItemLongClickListener((parent, view, pos, id) -> {
            memos.delete(ids.get(pos));
            Toast.makeText(this, "削除しました", Toast.LENGTH_SHORT).show();
            reload();
            return true;
        });
        findViewById(R.id.add).setOnClickListener(v -> open(-1));
    }

    @Override protected void onResume() {
        super.onResume();
        reload();
    }

    private void open(int id) {
        Intent i = new Intent(this, EditActivity.class);
        i.putExtra("id", id);
        startActivityForResult(i, REQ_EDIT);
    }

    private void reload() {
        ids.clear();
        ids.addAll(memos.ids());
        adapter.setNotifyOnChange(false);
        adapter.clear();
        for (int id : ids) {
            String t = memos.text(id).trim();
            int nl = t.indexOf('\n');
            adapter.add(nl >= 0 ? t.substring(0, nl) + " …" : (t.isEmpty() ? "（からっぽ）" : t));
        }
        adapter.notifyDataSetChanged();
        count.setText("メモ " + ids.size() + " 件（長押しで削除）");
    }

    @Override protected void onActivityResult(int req, int result, Intent data) {
        if (req == REQ_EDIT && result == RESULT_OK && data != null) {
            Toast.makeText(this, data.getStringExtra("msg"), Toast.LENGTH_SHORT).show();
        }
    }
}
