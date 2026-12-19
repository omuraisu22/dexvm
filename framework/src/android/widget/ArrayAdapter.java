package android.widget;

import android.content.Context;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

public class ArrayAdapter<T> extends BaseAdapter {
    private final Context context;
    private final int resource, fieldId;
    private int dropDownResource;
    private List<T> objects;
    private boolean notifyOnChange = true;

    public ArrayAdapter(Context c, int resource) { this(c, resource, 0, new ArrayList<T>()); }
    public ArrayAdapter(Context c, int resource, int textViewResourceId) { this(c, resource, textViewResourceId, new ArrayList<T>()); }
    public ArrayAdapter(Context c, int resource, T[] objects) { this(c, resource, 0, Arrays.asList(objects)); }
    public ArrayAdapter(Context c, int resource, int textViewResourceId, T[] objects) { this(c, resource, textViewResourceId, Arrays.asList(objects)); }
    public ArrayAdapter(Context c, int resource, List<T> objects) { this(c, resource, 0, objects); }
    public ArrayAdapter(Context c, int resource, int textViewResourceId, List<T> objects) {
        context = c; this.resource = resource; fieldId = textViewResourceId; this.objects = objects; dropDownResource = resource;
    }

    public Context getContext() { return context; }
    public void setNotifyOnChange(boolean b) { notifyOnChange = b; }
    @Override public void notifyDataSetChanged() { super.notifyDataSetChanged(); notifyOnChange = true; }
    private void changed() { if (notifyOnChange) notifyDataSetChanged(); }

    public void add(T o) { objects.add(o); changed(); }
    public void addAll(Collection<? extends T> c) { objects.addAll(c); changed(); }
    @SafeVarargs public final void addAll(T... items) { Collections.addAll(objects, items); changed(); }
    public void insert(T o, int index) { objects.add(index, o); changed(); }
    public void remove(T o) { objects.remove(o); changed(); }
    public void clear() { objects.clear(); changed(); }
    public void sort(Comparator<? super T> c) { Collections.sort(objects, c); changed(); }

    @Override public int getCount() { return objects.size(); }
    @Override public T getItem(int position) { return objects.get(position); }
    public int getPosition(T item) { return objects.indexOf(item); }
    @Override public long getItemId(int position) { return position; }

    @Override public View getView(int position, View convertView, ViewGroup parent) {
        return make(position, convertView, parent, resource);
    }
    public void setDropDownViewResource(int r) { dropDownResource = r; }
    @Override public View getDropDownView(int position, View convertView, ViewGroup parent) {
        return make(position, convertView, parent, dropDownResource);
    }

    private View make(int position, View convertView, ViewGroup parent, int res) {
        View view;
        if (convertView != null) view = convertView;
        else if ((res >>> 24) == 0x01) view = dexvm.Widgets.systemItem(context, res);   // android.R.layout.*
        else view = LayoutInflater.from(context).inflate(res, parent, false);
        TextView text;
        if (fieldId != 0) text = (TextView) view.findViewById(fieldId);
        else if (view instanceof TextView) text = (TextView) view;
        else text = (TextView) view.findViewById(android.R.id.text1);
        T item = getItem(position);
        if (text != null) text.setText(item instanceof CharSequence ? (CharSequence) item : String.valueOf(item));
        return view;
    }

    public static ArrayAdapter<CharSequence> createFromResource(Context c, int arrayId, int resource) {
        CharSequence[] items = c.getResources().getTextArray(arrayId);
        return new ArrayAdapter<>(c, resource, 0, new ArrayList<>(Arrays.asList(items)));
    }
}
