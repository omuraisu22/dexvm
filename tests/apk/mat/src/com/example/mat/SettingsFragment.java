package com.example.mat;

import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.TextView;
import android.widget.Toast;
import androidx.annotation.NonNull;
import androidx.fragment.app.Fragment;
import androidx.lifecycle.ViewModelProvider;
import com.google.android.material.switchmaterial.SwitchMaterial;
import com.google.android.material.textfield.TextInputEditText;
import com.google.android.material.textfield.TextInputLayout;

public class SettingsFragment extends Fragment {
    @Override public View onCreateView(@NonNull LayoutInflater inf, ViewGroup parent, Bundle b) {
        return inf.inflate(R.layout.fragment_settings, parent, false);
    }

    @Override public void onViewCreated(@NonNull View v, Bundle b) {
        TextInputLayout lay = v.findViewById(R.id.name_layout);
        TextInputEditText name = v.findViewById(R.id.name);
        SwitchMaterial sw = v.findViewById(R.id.dark);
        TextView count = v.findViewById(R.id.count);
        CountModel model = new ViewModelProvider(requireActivity()).get(CountModel.class);
        model.items.observe(getViewLifecycleOwner(), n -> count.setText("一覧の項目: " + n + " 個"));
        v.findViewById(R.id.save).setOnClickListener(x -> {
            String s = name.getText() == null ? "" : name.getText().toString().trim();
            if (s.isEmpty()) { lay.setError("名前を入れてください"); return; }
            lay.setError(null);
            Toast.makeText(getContext(), s + " さん、保存しました（通知 " + (sw.isChecked() ? "オン" : "オフ") + "）", Toast.LENGTH_SHORT).show();
        });
    }
}
