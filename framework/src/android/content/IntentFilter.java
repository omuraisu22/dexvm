package android.content;

import java.util.ArrayList;
import java.util.Iterator;

/** どの Intent を受け取るかの条件 */
public class IntentFilter implements android.os.Parcelable {
    public static final int SYSTEM_HIGH_PRIORITY = 1000, SYSTEM_LOW_PRIORITY = -1000;
    public static final int MATCH_CATEGORY_EMPTY = 0x100000, NO_MATCH_ACTION = -3, NO_MATCH_CATEGORY = -4;
    private final ArrayList<String> actions = new ArrayList<>(), cats = new ArrayList<>(), schemes = new ArrayList<>(), types = new ArrayList<>();
    private int priority;
    public IntentFilter() {}
    public IntentFilter(String action) { addAction(action); }
    public IntentFilter(String action, String type) { addAction(action); types.add(type); }
    public IntentFilter(IntentFilter o) { actions.addAll(o.actions); cats.addAll(o.cats); schemes.addAll(o.schemes); types.addAll(o.types); priority = o.priority; }
    public final void addAction(String a) { if (!actions.contains(a)) actions.add(a); }
    public final int countActions() { return actions.size(); }
    public final String getAction(int i) { return actions.get(i); }
    public final boolean hasAction(String a) { return actions.contains(a); }
    public final boolean matchAction(String a) { return actions.contains(a); }
    public final Iterator<String> actionsIterator() { return actions.iterator(); }
    public final void addCategory(String c) { if (!cats.contains(c)) cats.add(c); }
    public final int countCategories() { return cats.size(); }
    public final String getCategory(int i) { return cats.get(i); }
    public final boolean hasCategory(String c) { return cats.contains(c); }
    public final void addDataScheme(String s) { schemes.add(s); }
    public final void addDataType(String t) { types.add(t); }
    public final void addDataAuthority(String h, String p) {}
    public final void addDataPath(String p, int t) {}
    public final void setPriority(int p) { priority = p; }
    public final int getPriority() { return priority; }
    public final int match(String action, String type, String scheme, android.net.Uri data, java.util.Set<String> categories, String tag) {
        return action != null && !matchAction(action) ? NO_MATCH_ACTION : MATCH_CATEGORY_EMPTY;
    }
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {}
}
