package androidx.appcompat.app;

import android.graphics.drawable.Drawable;
import android.view.View;

/** DexVM 版の androidx の ActionBar。DexVM の帯（android.app.ActionBar）にそのまま渡す */
public class ActionBar {
    public static final int DISPLAY_USE_LOGO = 1, DISPLAY_SHOW_HOME = 2, DISPLAY_HOME_AS_UP = 4, DISPLAY_SHOW_TITLE = 8, DISPLAY_SHOW_CUSTOM = 16;
    public static final int NAVIGATION_MODE_STANDARD = 0, NAVIGATION_MODE_LIST = 1, NAVIGATION_MODE_TABS = 2;
    final android.app.ActionBar b;
    ActionBar(android.app.ActionBar b) { this.b = b; }

    public void setTitle(CharSequence t) { b.setTitle(t); }
    public void setTitle(int id) { b.setTitle(id); }
    public CharSequence getTitle() { return b.getTitle(); }
    public void setSubtitle(CharSequence t) { b.setSubtitle(t); }
    public void setSubtitle(int id) { b.setSubtitle(id); }
    public CharSequence getSubtitle() { return b.getSubtitle(); }
    public void setDisplayHomeAsUpEnabled(boolean v) { b.setDisplayHomeAsUpEnabled(v); }
    public void setHomeButtonEnabled(boolean v) { b.setHomeButtonEnabled(v); }
    public void setDisplayShowHomeEnabled(boolean v) { b.setDisplayShowHomeEnabled(v); }
    public void setDisplayShowTitleEnabled(boolean v) { b.setDisplayShowTitleEnabled(v); }
    public void setDisplayUseLogoEnabled(boolean v) { b.setDisplayUseLogoEnabled(v); }
    public void setDisplayShowCustomEnabled(boolean v) { b.setDisplayShowCustomEnabled(v); }
    public void setDisplayOptions(int o) { b.setDisplayOptions(o); }
    public void setDisplayOptions(int o, int mask) { b.setDisplayOptions(o, mask); }
    public int getDisplayOptions() { return b.getDisplayOptions(); }
    public void setHomeAsUpIndicator(int id) {}
    public void setHomeAsUpIndicator(Drawable d) {}
    public void setHomeActionContentDescription(int id) {}
    public void setHomeActionContentDescription(CharSequence s) {}
    public void setIcon(int id) {}
    public void setIcon(Drawable d) {}
    public void setLogo(int id) {}
    public void setLogo(Drawable d) {}
    public void setElevation(float e) {}
    public float getElevation() { return 0; }
    public void setBackgroundDrawable(Drawable d) { b.setBackgroundDrawable(d); }
    public void setCustomView(View v) { b.setCustomView(v); }
    public void setCustomView(int id) {}
    public View getCustomView() { return null; }
    public void show() { b.show(); }
    public void hide() { b.hide(); }
    public boolean isShowing() { return b.isShowing(); }
    public int getHeight() { return b.getHeight(); }
    public void setHideOnContentScrollEnabled(boolean v) {}
    public android.content.Context getThemedContext() { return (android.content.Context) b.dexvmActivity(); }
}
