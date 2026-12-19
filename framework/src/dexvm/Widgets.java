package dexvm;

import android.content.Context;
import android.view.View;
import android.widget.TextView;

/** android.R.layout.* の代わりに作る部品 */
public final class Widgets {
    private Widgets() {}
    public static View systemItem(Context c, int res) {
        TextView t = new TextView(c);
        t.setId(android.R.id.text1);
        t.setPadding(32, 28, 32, 28);
        t.setTextSize(17);
        t.setTextColor(0xde000000);
        return t;
    }
}
