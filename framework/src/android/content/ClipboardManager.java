package android.content;
public class ClipboardManager {
    public interface OnPrimaryClipChangedListener { void onPrimaryClipChanged(); }
    private ClipData clip;
    private final java.util.ArrayList<OnPrimaryClipChangedListener> ls = new java.util.ArrayList<>();
    public ClipboardManager() {}
    public void setPrimaryClip(ClipData c) { clip = c; for (OnPrimaryClipChangedListener l : new java.util.ArrayList<>(ls)) l.onPrimaryClipChanged(); }
    public ClipData getPrimaryClip() { return clip; }
    public ClipDescription getPrimaryClipDescription() { return clip == null ? null : clip.getDescription(); }
    public boolean hasPrimaryClip() { return clip != null; }
    public void clearPrimaryClip() { clip = null; }
    public boolean hasText() { return clip != null && clip.getItemCount() > 0 && clip.getItemAt(0).getText() != null; }
    public CharSequence getText() { return hasText() ? clip.getItemAt(0).getText() : null; }
    public void setText(CharSequence t) { setPrimaryClip(ClipData.newPlainText(null, t)); }
    public void addPrimaryClipChangedListener(OnPrimaryClipChangedListener l) { ls.add(l); }
    public void removePrimaryClipChangedListener(OnPrimaryClipChangedListener l) { ls.remove(l); }
}
