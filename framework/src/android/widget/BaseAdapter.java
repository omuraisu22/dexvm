package android.widget;

import android.database.DataSetObserver;
import android.view.View;
import android.view.ViewGroup;
import java.util.ArrayList;

public abstract class BaseAdapter implements ListAdapter, SpinnerAdapter {
    private final ArrayList<DataSetObserver> observers = new ArrayList<>();

    public void registerDataSetObserver(DataSetObserver o) { if (!observers.contains(o)) observers.add(o); }
    public void unregisterDataSetObserver(DataSetObserver o) { observers.remove(o); }
    public void notifyDataSetChanged() { for (DataSetObserver o : new ArrayList<>(observers)) o.onChanged(); }
    public void notifyDataSetInvalidated() { for (DataSetObserver o : new ArrayList<>(observers)) o.onInvalidated(); }

    public boolean hasStableIds() { return false; }
    public boolean areAllItemsEnabled() { return true; }
    public boolean isEnabled(int position) { return true; }
    public int getItemViewType(int position) { return 0; }
    public int getViewTypeCount() { return 1; }
    public boolean isEmpty() { return getCount() == 0; }
    public View getDropDownView(int position, View convertView, ViewGroup parent) { return getView(position, convertView, parent); }
}
