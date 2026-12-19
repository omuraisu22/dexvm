package android.view;

public interface Menu {
    int NONE = 0, FIRST = 1, CATEGORY_CONTAINER = 0x10000, CATEGORY_SYSTEM = 0x20000, CATEGORY_SECONDARY = 0x30000,
        CATEGORY_ALTERNATIVE = 0x40000, FLAG_APPEND_TO_GROUP = 1, FLAG_PERFORM_NO_CLOSE = 1, FLAG_ALWAYS_PERFORM_CLOSE = 2;
    MenuItem add(CharSequence title);
    MenuItem add(int titleRes);
    MenuItem add(int groupId, int itemId, int order, CharSequence title);
    MenuItem add(int groupId, int itemId, int order, int titleRes);
    SubMenu addSubMenu(CharSequence title);
    SubMenu addSubMenu(int titleRes);
    SubMenu addSubMenu(int groupId, int itemId, int order, CharSequence title);
    SubMenu addSubMenu(int groupId, int itemId, int order, int titleRes);
    void removeItem(int id);
    void removeGroup(int groupId);
    void clear();
    void setGroupCheckable(int group, boolean checkable, boolean exclusive);
    void setGroupVisible(int group, boolean visible);
    void setGroupEnabled(int group, boolean enabled);
    boolean hasVisibleItems();
    MenuItem findItem(int id);
    int size();
    MenuItem getItem(int index);
    void close();
    boolean performIdentifierAction(int id, int flags);
    void setQwertyMode(boolean b);
}
