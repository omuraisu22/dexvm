package android.text.method;
import android.text.Editable;
import android.view.KeyEvent;
import android.view.View;
public abstract class BaseKeyListener extends MetaKeyKeyListener implements KeyListener {
    public boolean backspace(View v, Editable t, int k, KeyEvent e) { return false; }
    public boolean forwardDelete(View v, Editable t, int k, KeyEvent e) { return false; }
    public boolean onKeyDown(View v, Editable t, int k, KeyEvent e) { return false; }
    public boolean onKeyUp(View v, Editable t, int k, KeyEvent e) { return false; }
    public boolean onKeyOther(View v, Editable t, KeyEvent e) { return false; }
    public void clearMetaKeyState(View v, Editable t, int s) {}
}
