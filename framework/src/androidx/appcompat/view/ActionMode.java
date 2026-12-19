package androidx.appcompat.view;

/** DexVM 版（文字を選んだときの帯などは、まだ出さない） */
public abstract class ActionMode {
    public interface Callback {
        boolean onCreateActionMode(ActionMode mode, android.view.Menu menu);
        boolean onPrepareActionMode(ActionMode mode, android.view.Menu menu);
        boolean onActionItemClicked(ActionMode mode, android.view.MenuItem item);
        void onDestroyActionMode(ActionMode mode);
    }
    public abstract void finish();
    public void setTitle(CharSequence t) {}
    public void setSubtitle(CharSequence t) {}
    public void invalidate() {}
}
