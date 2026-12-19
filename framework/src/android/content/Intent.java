package android.content;

import android.os.Bundle;
import java.io.Serializable;
import java.util.ArrayList;

/** DexVM の自前 Intent。いまは「アプリの中の別の Activity を開く」ためのもの */
public class Intent implements Cloneable, android.os.Parcelable {
    // Parcel に詰める（動作・行き先・データ・フラグ・追加の値）
    public static final Creator<Intent> CREATOR = new Creator<Intent>() {
        public Intent createFromParcel(android.os.Parcel p) {
            Intent i = new Intent();
            i.action = p.readString();
            i.data = p.readString();
            String pkg = p.readString(), cls = p.readString();
            if (cls != null) i.component = new ComponentName(pkg, cls);
            i.flags = p.readInt();
            i.extras = p.readBundle();
            return i;
        }
        public Intent[] newArray(int n) { return new Intent[n]; }
    };
    public int describeContents() { return 0; }
    public void writeToParcel(android.os.Parcel p, int f) {
        p.writeString(action);
        p.writeString(data);
        p.writeString(component == null ? null : component.getPackageName());
        p.writeString(component == null ? null : component.getClassName());
        p.writeInt(flags);
        p.writeBundle(extras);
    }
    private String action;
    private ComponentName component;
    private Bundle extras;
    private int flags;
    private String data;

    public Intent() {}
    public Intent(String action) { this.action = action; }
    public Intent(Context ctx, Class<?> cls) { setClass(ctx, cls); }
    public Intent(Intent o) {
        action = o.action; component = o.component; flags = o.flags; data = o.data;
        if (o.extras != null) extras = new Bundle(o.extras);
    }

    public Intent setClass(Context ctx, Class<?> cls) { component = new ComponentName(ctx, cls); return this; }
    public Intent setClassName(Context ctx, String cls) { component = new ComponentName(ctx, cls); return this; }
    public Intent setClassName(String pkg, String cls) { component = new ComponentName(pkg, cls); return this; }
    public Intent setComponent(ComponentName c) { component = c; return this; }
    public ComponentName getComponent() { return component; }
    public Intent setAction(String a) { action = a; return this; }
    public String getAction() { return action; }
    public Intent setFlags(int f) { flags = f; return this; }
    public Intent addFlags(int f) { flags |= f; return this; }
    public int getFlags() { return flags; }
    public Intent setPackage(String p) { return this; }
    public Intent addCategory(String c) { return this; }
    public Intent setType(String t) { return this; }
    public String getDataString() { return data; }

    private Bundle ex() { if (extras == null) extras = new Bundle(); return extras; }
    public Bundle getExtras() { return extras == null ? null : new Bundle(extras); }
    public Intent putExtras(Bundle b) { ex().putAll(b); return this; }
    public Intent putExtras(Intent i) { if (i.extras != null) ex().putAll(i.extras); return this; }
    public boolean hasExtra(String k) { return extras != null && extras.containsKey(k); }
    public void removeExtra(String k) { if (extras != null) extras.remove(k); }

    public Intent putExtra(String k, boolean v) { ex().putBoolean(k, v); return this; }
    public Intent putExtra(String k, byte v) { ex().map().put(k, v); return this; }
    public Intent putExtra(String k, char v) { ex().map().put(k, v); return this; }
    public Intent putExtra(String k, short v) { ex().map().put(k, v); return this; }
    public Intent putExtra(String k, int v) { ex().putInt(k, v); return this; }
    public Intent putExtra(String k, long v) { ex().putLong(k, v); return this; }
    public Intent putExtra(String k, float v) { ex().putFloat(k, v); return this; }
    public Intent putExtra(String k, double v) { ex().putDouble(k, v); return this; }
    public Intent putExtra(String k, String v) { ex().putString(k, v); return this; }
    public Intent putExtra(String k, CharSequence v) { ex().putCharSequence(k, v); return this; }
    public Intent putExtra(String k, Serializable v) { ex().putSerializable(k, v); return this; }
    public Intent putExtra(String k, Bundle v) { ex().putBundle(k, v); return this; }
    public Intent putExtra(String k, int[] v) { ex().putIntArray(k, v); return this; }
    public Intent putExtra(String k, String[] v) { ex().putStringArray(k, v); return this; }
    public Intent putStringArrayListExtra(String k, ArrayList<String> v) { ex().putStringArrayList(k, v); return this; }
    public Intent putIntegerArrayListExtra(String k, ArrayList<Integer> v) { ex().putIntegerArrayList(k, v); return this; }

    public String getStringExtra(String k) { return extras == null ? null : extras.getString(k); }
    public CharSequence getCharSequenceExtra(String k) { return extras == null ? null : extras.getCharSequence(k); }
    public int getIntExtra(String k, int d) { return extras == null ? d : extras.getInt(k, d); }
    public long getLongExtra(String k, long d) { return extras == null ? d : extras.getLong(k, d); }
    public boolean getBooleanExtra(String k, boolean d) { return extras == null ? d : extras.getBoolean(k, d); }
    public float getFloatExtra(String k, float d) { return extras == null ? d : extras.getFloat(k, d); }
    public double getDoubleExtra(String k, double d) { return extras == null ? d : extras.getDouble(k, d); }
    public Serializable getSerializableExtra(String k) { return extras == null ? null : extras.getSerializable(k); }
    public Bundle getBundleExtra(String k) { return extras == null ? null : extras.getBundle(k); }
    public int[] getIntArrayExtra(String k) { return extras == null ? null : extras.getIntArray(k); }
    public String[] getStringArrayExtra(String k) { return extras == null ? null : extras.getStringArray(k); }
    public ArrayList<String> getStringArrayListExtra(String k) { return extras == null ? null : extras.getStringArrayList(k); }
    public ArrayList<Integer> getIntegerArrayListExtra(String k) { return extras == null ? null : extras.getIntegerArrayList(k); }

    /** DexVM 用: 開く Activity のクラス名（無ければ null） */
    public String dexvmTarget() { return component == null ? null : component.getClassName(); }

    @Override public String toString() {
        return "Intent { " + (action != null ? "act=" + action + " " : "") + (component != null ? "cmp=" + component.getClassName() + " " : "") + "}";
    }
}
