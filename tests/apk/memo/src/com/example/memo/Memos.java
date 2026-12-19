package com.example.memo;

import android.content.Context;
import android.content.SharedPreferences;
import java.util.ArrayList;
import java.util.List;

/** メモの出し入れ（SharedPreferences に保存）。ids = "3,1,2" のような並び（新しい順） */
final class Memos {
    private final SharedPreferences p;
    Memos(Context c) { p = c.getSharedPreferences("memos", Context.MODE_PRIVATE); }

    List<Integer> ids() {
        List<Integer> r = new ArrayList<>();
        String s = p.getString("ids", "");
        if (!s.isEmpty()) for (String x : s.split(",")) r.add(Integer.parseInt(x));
        return r;
    }
    String text(int id) { return p.getString("memo_" + id, ""); }

    /** 保存して id を返す（id < 0 なら新しく作る） */
    int save(int id, String text) {
        List<Integer> ids = ids();
        SharedPreferences.Editor e = p.edit();
        if (id < 0) { id = p.getInt("next", 1); e.putInt("next", id + 1); }
        ids.remove(Integer.valueOf(id));
        ids.add(0, id);
        e.putString("memo_" + id, text).putString("ids", join(ids)).apply();
        return id;
    }
    void delete(int id) {
        List<Integer> ids = ids();
        ids.remove(Integer.valueOf(id));
        p.edit().remove("memo_" + id).putString("ids", join(ids)).apply();
    }
    private static String join(List<Integer> ids) {
        StringBuilder b = new StringBuilder();
        for (int i : ids) { if (b.length() > 0) b.append(','); b.append(i); }
        return b.toString();
    }
}
