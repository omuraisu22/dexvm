package com.example.compat;

import android.content.Intent;
import android.os.Bundle;
import android.view.Menu;
import android.view.MenuItem;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.TextView;
import android.widget.Toast;
import androidx.appcompat.app.ActionBar;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.content.ContextCompat;

public class MainActivity extends AppCompatActivity {
    private int count;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);
        ActionBar bar = getSupportActionBar();
        if (bar != null) bar.setSubtitle("サブタイトル");
        final EditText name = findViewById(R.id.name);
        final TextView result = findViewById(R.id.result);
        Button greet = findViewById(R.id.greet);
        greet.setOnClickListener(v -> {
            count++;
            String n = name.getText().toString().trim();
            result.setText(getString(R.string.hello) + "、" + (n.isEmpty() ? "だれか" : n) + "さん（" + count + " 回目）");
            result.setTextColor(ContextCompat.getColor(this, R.color.accent));
        });
        findViewById(R.id.dialog).setOnClickListener(v ->
            new AlertDialog.Builder(this)
                .setTitle("AppCompat のダイアログ")
                .setMessage("数を 0 にしますか？")
                .setPositiveButton("はい", (d, w) -> { count = 0; result.setText("0 にしました"); })
                .setNegativeButton("いいえ", null)
                .show());
        CheckBox check = findViewById(R.id.check);
        check.setOnCheckedChangeListener((b, on) -> result.setTextSize(on ? 28 : 18));
    }

    @Override
    public boolean onCreateOptionsMenu(Menu menu) {
        getMenuInflater().inflate(R.menu.main, menu);
        return true;
    }

    @Override
    public boolean onOptionsItemSelected(MenuItem item) {
        if (item.getItemId() == R.id.action_next) {
            Intent i = new Intent(this, SecondActivity.class);
            i.putExtra("count", count);
            startActivity(i);
            return true;
        }
        if (item.getItemId() == R.id.action_about) {
            Toast.makeText(this, "AppCompat の試験用アプリです", Toast.LENGTH_SHORT).show();
            return true;
        }
        return super.onOptionsItemSelected(item);
    }
}
