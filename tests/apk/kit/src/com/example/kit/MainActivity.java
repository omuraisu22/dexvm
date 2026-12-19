package com.example.kit;

import android.os.Bundle;
import android.util.Log;
import android.view.*;
import android.widget.TextView;
import androidx.appcompat.app.AppCompatActivity;
import androidx.fragment.app.Fragment;
import androidx.lifecycle.*;
import androidx.preference.PreferenceFragmentCompat;
import androidx.recyclerview.widget.*;
import androidx.viewpager2.adapter.FragmentStateAdapter;
import androidx.viewpager2.widget.ViewPager2;
import androidx.work.*;
import com.google.android.material.bottomnavigation.BottomNavigationView;
import com.google.android.material.chip.Chip;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.android.material.snackbar.Snackbar;
import com.google.android.material.tabs.*;

public class MainActivity extends AppCompatActivity {
    public static class Model extends ViewModel { public final MutableLiveData<String> status = new MutableLiveData<>("starting"); }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.main);
        setSupportActionBar(findViewById(R.id.toolbar));
        final Model m = new ViewModelProvider(this).get(Model.class);
        final ViewPager2 pager = findViewById(R.id.pager);
        pager.setAdapter(new FragmentStateAdapter(this) {
            public int getItemCount() { return 3; }
            public Fragment createFragment(int p) { return p == 0 ? new ListFrag() : p == 1 ? new LogFrag() : new Prefs(); }
        });
        TabLayout tabs = findViewById(R.id.tabs);
        new TabLayoutMediator(tabs, pager, (tab, p) -> tab.setText(new String[]{"List", "Log", "Settings"}[p])).attach();
        BottomNavigationView bn = findViewById(R.id.bottom);
        bn.setOnItemSelectedListener(it -> { int id = it.getItemId(); pager.setCurrentItem(id == R.id.nav_list ? 0 : id == R.id.nav_log ? 1 : 2); return true; });
        findViewById(R.id.fab).setOnClickListener(v -> new MaterialAlertDialogBuilder(this).setTitle("Probe").setMessage(Probe.ok + " ok / " + Probe.fail + " fail").setPositiveButton("OK", null).show());
        m.status.observe(this, s -> Log.i("KIT", "LiveData: " + s));
        Probe.runAll(this);
        m.status.setValue(Probe.ok + " ok / " + Probe.fail + " fail");
        Log.i("KIT", "SUMMARY " + Probe.ok + " ok / " + Probe.fail + " fail");
        try {
            WorkManager.getInstance(this).enqueue(new OneTimeWorkRequest.Builder(KitWorker.class).build());
            Log.i("KIT", "OK   WorkManager enqueue");
        } catch (Throwable e) { Log.i("KIT", "FAIL WorkManager enqueue : " + e); }
        Snackbar.make(pager, "Probe done", Snackbar.LENGTH_LONG).show();
    }

    @Override public boolean onCreateOptionsMenu(Menu menu) { menu.add("About"); return true; }

    public static class ListFrag extends Fragment {
        @Override public View onCreateView(LayoutInflater inf, ViewGroup parent, Bundle b) {
            RecyclerView rv = new RecyclerView(inf.getContext());
            rv.setLayoutManager(new LinearLayoutManager(inf.getContext()));
            rv.addItemDecoration(new DividerItemDecoration(inf.getContext(), DividerItemDecoration.VERTICAL));
            rv.setAdapter(new RecyclerView.Adapter<RecyclerView.ViewHolder>() {
                public RecyclerView.ViewHolder onCreateViewHolder(ViewGroup p, int t) { return new RecyclerView.ViewHolder(LayoutInflater.from(p.getContext()).inflate(R.layout.row, p, false)) {}; }
                public void onBindViewHolder(RecyclerView.ViewHolder h, int i) {
                    ((TextView) h.itemView.findViewById(R.id.title)).setText("Item " + i);
                    ((TextView) h.itemView.findViewById(R.id.sub)).setText("ConstraintLayout + MaterialCardView");
                    ((Chip) h.itemView.findViewById(R.id.chip)).setText("#" + i);
                }
                public int getItemCount() { return 100; }
            });
            return rv;
        }
    }
    public static class LogFrag extends Fragment {
        @Override public View onCreateView(LayoutInflater inf, ViewGroup parent, Bundle b) {
            androidx.core.widget.NestedScrollView sv = new androidx.core.widget.NestedScrollView(inf.getContext());
            TextView tv = new TextView(inf.getContext()); tv.setText(Probe.report); tv.setTextIsSelectable(true); tv.setPadding(16, 16, 16, 16);
            sv.addView(tv); return sv;
        }
    }
    public static class Prefs extends PreferenceFragmentCompat {
        @Override public void onCreatePreferences(Bundle b, String root) { setPreferencesFromResource(R.xml.prefs, root); }
    }
}
