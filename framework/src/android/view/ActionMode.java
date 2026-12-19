package android.view;
public abstract class ActionMode {
    public static final int TYPE_PRIMARY = 0, TYPE_FLOATING = 1, DEFAULT_HIDE_DURATION = -1;
    private Object tag;
    public void setTag(Object t) { tag = t; }
    public Object getTag() { return tag; }
    public abstract void setTitle(CharSequence t);
    public abstract void setTitle(int r);
    public abstract void setSubtitle(CharSequence t);
    public abstract void setSubtitle(int r);
    public void setTitleOptionalHint(boolean b) {}
    public boolean getTitleOptionalHint() { return false; }
    public boolean isTitleOptional() { return false; }
    public abstract void setCustomView(View v);
    public void setType(int t) {}
    public int getType() { return TYPE_PRIMARY; }
    public abstract void invalidate();
    public void invalidateContentRect() {}
    public void hide(long d) {}
    public abstract void finish();
    public abstract Menu getMenu();
    public abstract CharSequence getTitle();
    public abstract CharSequence getSubtitle();
    public abstract View getCustomView();
    public abstract MenuInflater getMenuInflater();
    public interface Callback {
        boolean onCreateActionMode(ActionMode m, Menu menu);
        boolean onPrepareActionMode(ActionMode m, Menu menu);
        boolean onActionItemClicked(ActionMode m, MenuItem i);
        void onDestroyActionMode(ActionMode m);
    }
    public static abstract class Callback2 implements Callback {
        public void onGetContentRect(ActionMode m, View v, android.graphics.Rect r) { r.set(0, 0, v.getWidth(), v.getHeight()); }
    }
}
