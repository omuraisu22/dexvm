package dexvm;

import android.graphics.drawable.Drawable;
import android.view.MenuItem;
import android.view.SubMenu;
import android.view.View;

public class MenuItemImpl implements MenuItem {
    final int id, group, order;
    CharSequence title, condensed;
    public String iconSpec;
    Drawable icon;
    boolean checkable, checked, visible = true, enabled = true;
    int show;
    OnMenuItemClickListener listener;
    android.content.Intent intent;
    SubMenu sub;
    View actionView;

    android.content.Context ctx;
    public MenuItemImpl(int group, int id, int order, CharSequence title) { this.group = group; this.id = id; this.order = order; this.title = title; }
    public int getItemId() { return id; }
    public int getGroupId() { return group; }
    public int getOrder() { return order; }
    public MenuItem setTitle(CharSequence t) { title = t; return this; }
    public MenuItem setTitle(int r) { title = ctx != null ? ctx.getString(r) : String.valueOf(r); return this; }
    public CharSequence getTitle() { return title; }
    public MenuItem setTitleCondensed(CharSequence t) { condensed = t; return this; }
    public CharSequence getTitleCondensed() { return condensed != null ? condensed : title; }
    public MenuItem setIcon(Drawable d) { icon = d; iconSpec = d == null ? null : d.dexvmSpec(); return this; }
    public MenuItem setIcon(int r) { iconSpec = r == 0 ? null : Host.drawableSpec(r); return this; }
    public Drawable getIcon() { return icon != null ? icon : iconSpec == null ? null : new Draw(iconSpec, 24, 24); }
    public MenuItem setIntent(android.content.Intent i) { intent = i; return this; }
    public android.content.Intent getIntent() { return intent; }
    public MenuItem setShortcut(char n, char a) { return this; }
    public MenuItem setNumericShortcut(char c) { return this; }
    public MenuItem setAlphabeticShortcut(char c) { return this; }
    public MenuItem setCheckable(boolean b) { checkable = b; return this; }
    public boolean isCheckable() { return checkable; }
    public MenuItem setChecked(boolean b) { checked = b; return this; }
    public boolean isChecked() { return checked; }
    public MenuItem setVisible(boolean b) { visible = b; return this; }
    public boolean isVisible() { return visible; }
    public MenuItem setEnabled(boolean b) { enabled = b; return this; }
    public boolean isEnabled() { return enabled; }
    public boolean hasSubMenu() { return sub != null; }
    public SubMenu getSubMenu() { return sub; }
    public MenuItem setOnMenuItemClickListener(OnMenuItemClickListener l) { listener = l; return this; }
    public void setShowAsAction(int a) { show = a; }
    public MenuItem setShowAsActionFlags(int a) { show = a; return this; }
    public MenuItem setActionView(View v) { actionView = v; return this; }
    public MenuItem setActionView(int id) { return this; }
    public View getActionView() { return actionView; }
    public boolean expandActionView() { return false; }
    public boolean collapseActionView() { return false; }
    public boolean isActionViewExpanded() { return false; }
    @Override public String toString() { return String.valueOf(title); }
}
