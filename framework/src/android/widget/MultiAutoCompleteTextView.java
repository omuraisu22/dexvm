package android.widget;
import android.content.Context;
import android.util.AttributeSet;
public class MultiAutoCompleteTextView extends AutoCompleteTextView {
    public interface Tokenizer { int findTokenStart(CharSequence t, int c); int findTokenEnd(CharSequence t, int c); CharSequence terminateToken(CharSequence t); }
    public MultiAutoCompleteTextView(Context c) { super(c); }
    public MultiAutoCompleteTextView(Context c, AttributeSet a) { super(c, a); }
    public MultiAutoCompleteTextView(Context c, AttributeSet a, int s) { super(c, a, s); }
    public void setTokenizer(Tokenizer t) {}
}
