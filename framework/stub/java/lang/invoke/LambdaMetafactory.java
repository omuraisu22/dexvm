package java.lang.invoke;

/** javac が「->」を書くために見るだけ（d8 が書き換えるので、jar には入れない） */
public final class LambdaMetafactory {
    public static CallSite metafactory(MethodHandles.Lookup l, String n, MethodType t, MethodType a, MethodHandle b, MethodType c) { return null; }
    public static CallSite altMetafactory(MethodHandles.Lookup l, String n, MethodType t, Object... args) { return null; }
}
