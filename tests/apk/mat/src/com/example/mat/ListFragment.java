package com.example.mat;

import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;
import androidx.annotation.NonNull;
import androidx.fragment.app.Fragment;
import androidx.lifecycle.ViewModelProvider;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;
import com.google.android.material.snackbar.Snackbar;
import java.util.ArrayList;
import java.util.List;

public class ListFragment extends Fragment {
    final List<String> items = new ArrayList<>();
    CountModel model;

    @Override public View onCreateView(@NonNull LayoutInflater inf, ViewGroup parent, Bundle b) {
        return inf.inflate(R.layout.fragment_list, parent, false);
    }

    @Override public void onViewCreated(@NonNull View v, Bundle b) {
        model = new ViewModelProvider(requireActivity()).get(CountModel.class);
        int n = model.items.getValue();
        for (int i = 1; i <= n; i++) items.add("項目 " + i);
        RecyclerView list = v.findViewById(R.id.list);
        list.setLayoutManager(new LinearLayoutManager(getContext()));
        Adapter a = new Adapter();
        list.setAdapter(a);
        v.findViewById(R.id.fab).setOnClickListener(x -> {
            items.add("項目 " + (items.size() + 1));
            a.notifyItemInserted(items.size() - 1);
            list.scrollToPosition(items.size() - 1);
            model.items.setValue(items.size());
        });
    }

    class Holder extends RecyclerView.ViewHolder {
        final TextView title, sub;
        Holder(View v) { super(v); title = v.findViewById(R.id.title); sub = v.findViewById(R.id.sub); }
    }

    class Adapter extends RecyclerView.Adapter<Holder> {
        @NonNull @Override public Holder onCreateViewHolder(@NonNull ViewGroup p, int type) {
            return new Holder(LayoutInflater.from(p.getContext()).inflate(R.layout.item_row, p, false));
        }
        @Override public void onBindViewHolder(@NonNull Holder h, int pos) {
            h.title.setText(items.get(pos));
            h.sub.setText((pos + 1) + " 番目の行です");
            h.itemView.setOnClickListener(x -> Snackbar.make(x, items.get(h.getAdapterPosition()) + " を押しました", Snackbar.LENGTH_SHORT).show());
        }
        @Override public int getItemCount() { return items.size(); }
    }
}
