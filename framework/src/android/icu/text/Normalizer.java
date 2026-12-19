package android.icu.text;

/** DexVM 版（QuickCheckResult だけ） */
public final class Normalizer {
    public static final class QuickCheckResult { private QuickCheckResult() {} }
    public static final QuickCheckResult NO = new QuickCheckResult();
    public static final QuickCheckResult YES = new QuickCheckResult();
    public static final QuickCheckResult MAYBE = new QuickCheckResult();
}
