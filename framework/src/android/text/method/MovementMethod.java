package android.text.method;
import android.text.Spannable;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.widget.TextView;
public interface MovementMethod {
    void initialize(TextView w, Spannable t);
    boolean onKeyDown(TextView w, Spannable t, int k, KeyEvent e);
    boolean onKeyUp(TextView w, Spannable t, int k, KeyEvent e);
    boolean onKeyOther(TextView w, Spannable t, KeyEvent e);
    void onTakeFocus(TextView w, Spannable t, int d);
    boolean onTrackballEvent(TextView w, Spannable t, MotionEvent e);
    boolean onTouchEvent(TextView w, Spannable t, MotionEvent e);
    boolean onGenericMotionEvent(TextView w, Spannable t, MotionEvent e);
    boolean canSelectArbitrarily();
}
