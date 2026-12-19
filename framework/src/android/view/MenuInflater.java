package android.view;

import android.content.Context;

/** res/menu の XML からメニューを作る（XML は Swift が読む） */
public class MenuInflater {
    private final Context c;
    public MenuInflater(Context c) { this.c = c; }
    public void inflate(int id, Menu menu) {
        String[] rows = dexvm.Host.menuXml(id);
        if (rows == null) return;
        for (String row : rows) {
            String[] f = row.split("\t", -1);
            MenuItem it = menu.add(Integer.parseInt(f[9]), Integer.parseInt(f[0]), Integer.parseInt(f[4]), f[1]);
            if (it instanceof dexvm.MenuItemImpl && !f[2].isEmpty()) ((dexvm.MenuItemImpl) it).iconSpec = f[2];
            it.setShowAsAction(Integer.parseInt(f[3]));
            it.setCheckable(f[5].equals("1"));
            it.setChecked(f[6].equals("1"));
            it.setVisible(!f[7].equals("0"));
            it.setEnabled(!f[8].equals("0"));
        }
    }
}
