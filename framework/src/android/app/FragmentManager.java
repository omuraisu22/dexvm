package android.app;

/** 古い FragmentManager。入れた Fragment を名前で覚えるだけ（画面には出さない） */
public class FragmentManager {
    private static final java.util.HashMap<String, Fragment> all = new java.util.HashMap<>();
    public FragmentManager() {}
    public Fragment findFragmentByTag(String tag) { return all.get(tag); }
    public FragmentTransaction beginTransaction() { return new FragmentTransaction(all); }
    public boolean executePendingTransactions() { return true; }
}
