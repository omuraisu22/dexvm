package android.content;

public final class ComponentName {
    private final String pkg, cls;
    public ComponentName(String pkg, String cls) { this.pkg = pkg; this.cls = cls; }
    public ComponentName(Context ctx, String cls) { this(ctx.getPackageName(), cls); }
    public ComponentName(Context ctx, Class<?> cls) { this(ctx.getPackageName(), cls.getName()); }
    public String getPackageName() { return pkg; }
    public String getClassName() { return cls; }
    public String getShortClassName() { return cls.startsWith(pkg + ".") ? cls.substring(pkg.length()) : cls; }
    public String flattenToString() { return pkg + "/" + cls; }
    public String flattenToShortString() { return pkg + "/" + getShortClassName(); }
    public static ComponentName unflattenFromString(String s) {
        int i = s.indexOf('/');
        if (i < 0 || i + 1 >= s.length()) return null;
        String p = s.substring(0, i), c = s.substring(i + 1);
        if (c.startsWith(".")) c = p + c;
        return new ComponentName(p, c);
    }
    public static ComponentName createRelative(String pkg, String cls) { return new ComponentName(pkg, cls.startsWith(".") ? pkg + cls : cls); }
    public String toShortString() { return "{" + pkg + "/" + cls + "}"; }
    @Override public boolean equals(Object o) { return o instanceof ComponentName && ((ComponentName) o).pkg.equals(pkg) && ((ComponentName) o).cls.equals(cls); }
    @Override public int hashCode() { return pkg.hashCode() + cls.hashCode(); }
    @Override public String toString() { return "ComponentInfo{" + pkg + "/" + cls + "}"; }
}
