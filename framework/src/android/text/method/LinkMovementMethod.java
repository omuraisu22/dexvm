package android.text.method;
public class LinkMovementMethod extends ScrollingMovementMethod {
    private static LinkMovementMethod inst;
    public static MovementMethod getInstance() { if (inst == null) inst = new LinkMovementMethod(); return inst; }
}
