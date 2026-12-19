package android.text.method;
import android.text.Editable;
import android.view.KeyEvent;
import android.view.View;
public interface KeyListener {
    int getInputType();
    boolean onKeyDown(View v, Editable t, int k, KeyEvent e);
    boolean onKeyUp(View v, Editable t, int k, KeyEvent e);
    boolean onKeyOther(View v, Editable t, KeyEvent e);
    void clearMetaKeyState(View v, Editable t, int s);
}
