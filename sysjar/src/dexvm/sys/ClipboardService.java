package dexvm.sys;

import android.content.ClipData;
import android.content.ClipDescription;
import android.content.IClipboard;
import android.content.IOnPrimaryClipChangedListener;
import java.util.ArrayList;

/** 本物の ClipboardService（"clipboard"）の代わり。アプリの中だけのクリップボード */
public abstract class ClipboardService extends ClipboardServiceDefaults {
    private ClipData clip;
    private final ArrayList<IOnPrimaryClipChangedListener> listeners = new ArrayList<>();

    @Override public void setPrimaryClip(ClipData c, String pkg, String tag, int userId, int deviceId) {
        clip = c;
        for (IOnPrimaryClipChangedListener l : new ArrayList<>(listeners)) { try { l.dispatchPrimaryClipChanged(); } catch (Exception ignored) {} }
    }
    @Override public void setPrimaryClipAsPackage(ClipData c, String pkg, String tag, int userId, int deviceId, String sourcePackage) { setPrimaryClip(c, pkg, tag, userId, deviceId); }
    @Override public ClipData getPrimaryClip(String pkg, String tag, int userId, int deviceId) { return clip; }
    @Override public ClipDescription getPrimaryClipDescription(String pkg, String tag, int userId, int deviceId) { return clip == null ? null : clip.getDescription(); }
    @Override public boolean hasPrimaryClip(String pkg, String tag, int userId, int deviceId) { return clip != null; }
    @Override public boolean hasClipboardText(String pkg, String tag, int userId, int deviceId) {
        if (clip == null || clip.getItemCount() == 0) return false;
        CharSequence t = clip.getItemAt(0).getText();
        return t != null && t.length() > 0;
    }
    @Override public String getPrimaryClipSource(String pkg, String tag, int userId, int deviceId) { return clip == null ? null : Sys.app("package"); }
    @Override public void addPrimaryClipChangedListener(IOnPrimaryClipChangedListener l, String pkg, String tag, int userId, int deviceId) { listeners.add(l); }
    @Override public void removePrimaryClipChangedListener(IOnPrimaryClipChangedListener l, String pkg, String tag, int userId, int deviceId) { listeners.remove(l); }
    // step51
    @Override public void clearPrimaryClip(String pkg, String tag, int userId, int deviceId) {
        clip = null;
        for (IOnPrimaryClipChangedListener l : new ArrayList<>(listeners)) { try { l.dispatchPrimaryClipChanged(); } catch (Exception ignored) {} }
    }
    @Override public boolean areClipboardAccessNotificationsEnabledForUser(int userId) { return false; }
}
