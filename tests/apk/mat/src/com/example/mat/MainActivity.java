package com.example.mat;

import android.os.Bundle;
import androidx.appcompat.app.AppCompatActivity;
import androidx.fragment.app.Fragment;

public class MainActivity extends AppCompatActivity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.activity_main);
        getSupportActionBar().setSubtitle("Fragment と一覧");
        if (b == null) show(new ListFragment());
        findViewById(R.id.tab_list).setOnClickListener(v -> show(new ListFragment()));
        findViewById(R.id.tab_settings).setOnClickListener(v -> show(new SettingsFragment()));
    }
    void show(Fragment f) {
        getSupportFragmentManager().beginTransaction().replace(R.id.container, f).commit();
    }
}
