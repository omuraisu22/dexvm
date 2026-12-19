package android.app;

public class FragmentTransaction {
    private final java.util.HashMap<String, Fragment> all;
    FragmentTransaction(java.util.HashMap<String, Fragment> m) { all = m; }
    public FragmentTransaction add(Fragment f, String tag) { f.tag = tag; all.put(tag + "@" + System.identityHashCode(f), f); return this; }
    public int commit() { return 0; }
    public int commitAllowingStateLoss() { return 0; }
}
