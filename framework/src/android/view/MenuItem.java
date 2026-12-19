package android.view;

import android.graphics.drawable.Drawable;

public interface MenuItem {
    int SHOW_AS_ACTION_NEVER = 0, SHOW_AS_ACTION_IF_ROOM = 1, SHOW_AS_ACTION_ALWAYS = 2, SHOW_AS_ACTION_WITH_TEXT = 4,
        SHOW_AS_ACTION_COLLAPSE_ACTION_VIEW = 8;
    int getItemId();
    int getGroupId();
    int getOrder();
    MenuItem setTitle(CharSequence t);
    MenuItem setTitle(int id);
    CharSequence getTitle();
    MenuItem setTitleCondensed(CharSequence t);
    CharSequence getTitleCondensed();
    MenuItem setIcon(Drawable d);
    MenuItem setIcon(int id);
    Drawable getIcon();
    MenuItem setIntent(android.content.Intent i);
    android.content.Intent getIntent();
    MenuItem setShortcut(char n, char a);
    MenuItem setNumericShortcut(char c);
    MenuItem setAlphabeticShortcut(char c);
    MenuItem setCheckable(boolean b);
    boolean isCheckable();
    MenuItem setChecked(boolean b);
    boolean isChecked();
    MenuItem setVisible(boolean b);
    boolean isVisible();
    MenuItem setEnabled(boolean b);
    boolean isEnabled();
    boolean hasSubMenu();
    SubMenu getSubMenu();
    MenuItem setOnMenuItemClickListener(OnMenuItemClickListener l);
    void setShowAsAction(int a);
    MenuItem setShowAsActionFlags(int a);
    MenuItem setActionView(View v);
    MenuItem setActionView(int id);
    View getActionView();
    boolean expandActionView();
    boolean collapseActionView();
    boolean isActionViewExpanded();
    interface OnActionExpandListener { boolean onMenuItemActionExpand(MenuItem item); boolean onMenuItemActionCollapse(MenuItem item); }
    default char getAlphabeticShortcut() { return 0; }
    default char getNumericShortcut() { return 0; }
    default int getAlphabeticModifiers() { return 0x1000; }
    default int getNumericModifiers() { return 0x1000; }
    default MenuItem setAlphabeticShortcut(char c, int m) { return setAlphabeticShortcut(c); }
    default MenuItem setNumericShortcut(char c, int m) { return setNumericShortcut(c); }
    default MenuItem setShortcut(char n, char a, int nm, int am) { return setShortcut(n, a); }
    default ContextMenu.ContextMenuInfo getMenuInfo() { return null; }
    default MenuItem setContentDescription(CharSequence d) { return this; }
    default CharSequence getContentDescription() { return null; }
    default MenuItem setTooltipText(CharSequence t) { return this; }
    default CharSequence getTooltipText() { return null; }
    default MenuItem setIconTintList(android.content.res.ColorStateList t) { return this; }
    default android.content.res.ColorStateList getIconTintList() { return null; }
    default MenuItem setIconTintMode(android.graphics.PorterDuff.Mode m) { return this; }
    default android.graphics.PorterDuff.Mode getIconTintMode() { return null; }
    default MenuItem setOnActionExpandListener(OnActionExpandListener l) { return this; }
    interface OnMenuItemClickListener { boolean onMenuItemClick(MenuItem item); }
}
