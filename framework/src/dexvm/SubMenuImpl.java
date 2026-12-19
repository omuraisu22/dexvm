package dexvm;

import android.content.Context;
import android.view.MenuItem;
import android.view.SubMenu;

public class SubMenuImpl extends MenuImpl implements SubMenu {
    final MenuItemImpl item;
    public SubMenuImpl(Context c, MenuItemImpl item) { super(c); this.item = item; }
    public SubMenu setHeaderTitle(CharSequence t) { return this; }
    public SubMenu setHeaderTitle(int id) { return this; }
    public SubMenu setIcon(int id) { item.setIcon(id); return this; }
    public SubMenu setIcon(android.graphics.drawable.Drawable d) { item.setIcon(d); return this; }
    public MenuItem getItem() { return item; }
    public void clearHeader() {}
}
