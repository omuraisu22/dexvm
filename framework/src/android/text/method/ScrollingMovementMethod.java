package android.text.method;
public class ScrollingMovementMethod extends BaseMovementMethod {
    private static ScrollingMovementMethod inst;
    public static MovementMethod getInstance() { if (inst == null) inst = new ScrollingMovementMethod(); return inst; }
}
