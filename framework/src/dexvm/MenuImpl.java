package dexvm;

import android.content.Context;
import android.view.Menu;
import android.view.MenuItem;
import android.view.SubMenu;
import java.util.ArrayList;

/** メニュー（Activity の右上の ⋮）。Swift は dexvmItems で中身をもらい、dexvmPerform で押したことを伝える */
public class MenuImpl implements Menu {
    final Context c;
    final ArrayList<MenuItemImpl> items = new ArrayList<>();
    public MenuImpl(Context c) { this.c = c; }

    public MenuItem add(CharSequence t) { return add(0, 0, 0, t); }
    public MenuItem add(int r) { return add(0, 0, 0, c.getString(r)); }
    public MenuItem add(int g, int id, int order, int r) { return add(g, id, order, c.getString(r)); }
    public MenuItem add(int g, int id, int order, CharSequence t) {
        MenuItemImpl it = new MenuItemImpl(g, id, order, t);
        it.ctx = c;
        int i = items.size();
        while (i > 0 && items.get(i - 1).order > order) i--;
        items.add(i, it);
        return it;
    }
    public SubMenu addSubMenu(CharSequence t) { return addSubMenu(0, 0, 0, t); }
    public SubMenu addSubMenu(int r) { return addSubMenu(0, 0, 0, c.getString(r)); }
    public SubMenu addSubMenu(int g, int id, int order, int r) { return addSubMenu(g, id, order, c.getString(r)); }
    public SubMenu addSubMenu(int g, int id, int order, CharSequence t) {
        MenuItemImpl it = (MenuItemImpl) add(g, id, order, t);
        SubMenuImpl s = new SubMenuImpl(c, it);
        it.sub = s;
        return s;
    }
    public void removeItem(int id) { items.removeIf(x -> x.id == id); }
    public void removeGroup(int g) { items.removeIf(x -> x.group == g); }
    public void clear() { items.clear(); }
    public void setGroupCheckable(int g, boolean ch, boolean ex) { for (MenuItemImpl x : items) if (x.group == g) x.checkable = ch; }
    public void setGroupVisible(int g, boolean v) { for (MenuItemImpl x : items) if (x.group == g) x.visible = v; }
    public void setGroupEnabled(int g, boolean e) { for (MenuItemImpl x : items) if (x.group == g) x.enabled = e; }
    public boolean hasVisibleItems() { for (MenuItemImpl x : items) if (x.visible) return true; return false; }
    public MenuItem findItem(int id) {
        for (MenuItemImpl x : items) {
            if (x.id == id) return x;
            if (x.sub != null) { MenuItem f = x.sub.findItem(id); if (f != null) return f; }
        }
        return null;
    }
    public int size() { return items.size(); }
    public MenuItem getItem(int i) { return items.get(i); }
    public void close() {}
    public boolean performIdentifierAction(int id, int flags) { return false; }
    public void setQwertyMode(boolean b) {}

    private ArrayList<MenuItemImpl> shown() {
        ArrayList<MenuItemImpl> r = new ArrayList<>();
        for (MenuItemImpl x : items) if (x.visible) r.add(x);
        return r;
    }
    /** 出す項目: 1 項目 = 「題 \u001f 画像の印 \u001f showAsAction \u001f 押せる \u001f チェック（-1 なし 0 1）」、項目の間は \u001e */
    public String dexvmItems() {
        StringBuilder sb = new StringBuilder();
        for (MenuItemImpl x : shown()) {
            if (sb.length() > 0) sb.append('\u001e');
            sb.append(x.title == null ? "" : x.title.toString().replace('\u001e', ' ').replace('\u001f', ' ')).append('\u001f')
              .append(x.iconSpec == null ? "" : x.iconSpec).append('\u001f')
              .append(x.show).append('\u001f').append(x.enabled ? 1 : 0).append('\u001f')
              .append(x.checkable ? (x.checked ? 1 : 0) : -1);
        }
        return sb.toString();
    }
    /** i 番目（出ている項目の）を押した */
    public MenuItem dexvmItem(int i) {
        ArrayList<MenuItemImpl> s = shown();
        return i >= 0 && i < s.size() ? s.get(i) : null;
    }
    public static boolean dexvmClick(MenuItem it) {
        MenuItemImpl x = (MenuItemImpl) it;
        return x.listener != null && x.listener.onMenuItemClick(x);
    }
    public static MenuItem dexvmHome() { return new MenuItemImpl(0, 0x0102002c, 0, "home"); }
}
