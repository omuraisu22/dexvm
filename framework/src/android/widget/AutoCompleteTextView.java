package android.widget;
import android.content.Context;
import android.util.AttributeSet;
/** 候補は出さない入力欄 */
public class AutoCompleteTextView extends EditText implements Filter.FilterListener {
    public interface Validator { boolean isValid(CharSequence t); CharSequence fixText(CharSequence t); }
    public interface OnDismissListener { void onDismiss(); }
    private ListAdapter adapter; private int threshold = 2;
    private AdapterView.OnItemClickListener click;
    public AutoCompleteTextView(Context c) { super(c); }
    public AutoCompleteTextView(Context c, AttributeSet a) { super(c, a); }
    public AutoCompleteTextView(Context c, AttributeSet a, int s) { super(c, a, s); }
    public <T extends ListAdapter & Filterable> void setAdapter(T a) { adapter = a; }
    public ListAdapter getAdapter() { return adapter; }
    public void setThreshold(int t) { threshold = t; }
    public int getThreshold() { return threshold; }
    public void setOnItemClickListener(AdapterView.OnItemClickListener l) { click = l; }
    public AdapterView.OnItemClickListener getOnItemClickListener() { return click; }
    public void setOnItemSelectedListener(AdapterView.OnItemSelectedListener l) {}
    public void setOnDismissListener(OnDismissListener l) {}
    public void setDropDownBackgroundDrawable(android.graphics.drawable.Drawable d) {}
    public void setDropDownBackgroundResource(int r) {}
    public void setDropDownWidth(int w) {}
    public void setDropDownHeight(int h) {}
    public void setDropDownAnchor(int id) {}
    public void setDropDownVerticalOffset(int o) {}
    public void setDropDownHorizontalOffset(int o) {}
    public void setValidator(Validator v) {}
    public void showDropDown() {}
    public void dismissDropDown() {}
    public boolean isPopupShowing() { return false; }
    public boolean enoughToFilter() { return getText().length() >= threshold; }
    public void performCompletion() {}
    public void clearListSelection() {}
    public void setListSelection(int p) {}
    public int getListSelection() { return -1; }
    public void setText(CharSequence t, boolean filter) { setText(t); }
    public void onFilterComplete(int count) {}
    protected void performFiltering(CharSequence t, int key) {}
    protected CharSequence convertSelectionToString(Object o) { return String.valueOf(o); }
    protected void replaceText(CharSequence t) { setText(t); }
}
