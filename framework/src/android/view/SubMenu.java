package android.view;

public interface SubMenu extends Menu {
    SubMenu setHeaderTitle(CharSequence t);
    SubMenu setHeaderTitle(int id);
    SubMenu setIcon(int id);
    SubMenu setIcon(android.graphics.drawable.Drawable d);
    MenuItem getItem();
    void clearHeader();
}
