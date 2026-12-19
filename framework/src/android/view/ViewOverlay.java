package android.view;
public class ViewOverlay {
    final java.util.ArrayList<android.graphics.drawable.Drawable> ds = new java.util.ArrayList<>();
    public void add(android.graphics.drawable.Drawable d) { ds.add(d); }
    public void remove(android.graphics.drawable.Drawable d) { ds.remove(d); }
    public void clear() { ds.clear(); }
}
