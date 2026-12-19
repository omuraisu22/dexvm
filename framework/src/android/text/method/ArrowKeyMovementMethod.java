package android.text.method;
public class ArrowKeyMovementMethod extends BaseMovementMethod {
    private static ArrowKeyMovementMethod inst;
    public static MovementMethod getInstance() { if (inst == null) inst = new ArrowKeyMovementMethod(); return inst; }
    @Override public boolean canSelectArbitrarily() { return true; }
}
