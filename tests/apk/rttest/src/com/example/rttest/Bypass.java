package com.example.rttest;

import android.util.Log;
import java.lang.invoke.MethodHandle;
import java.lang.invoke.MethodHandleInfo;
import java.lang.invoke.MethodHandles;
import java.lang.reflect.Field;
import java.lang.reflect.Member;
import java.lang.reflect.Method;

/** HiddenApiBypass の初めの所と getDeclaredMethods と同じ順で Unsafe を使う（ART の並びを当てにした場所で読む） */
public class Bypass {
    @SuppressWarnings("unused") static public class HMethodHandle {
        private final Object type = null; private Object nominalType; private Object cachedSpreadInvoker;
        protected final int handleKind = 0; protected final long artFieldOrMethod = 0;
    }
    @SuppressWarnings("unused") static final public class HMethodHandleImpl extends HMethodHandle { private final Object info = null; }
    @SuppressWarnings("unused") static final public class HHandleInfo { private final Member member = null; private final Object handle = null; }
    @SuppressWarnings("unused") static final public class HClass {
        private transient ClassLoader classLoader; private transient Class<?> componentType; private transient Object dexCache;
        private transient Object extData; private transient Object[] ifTable; private transient String name;
        private transient Class<?> superClass; private transient Object vtable; private transient long iFields;
        private transient long methods; private transient long sFields; private transient int accessFlags;
        private transient int classFlags; private transient int classSize; private transient int clinitThreadId;
        private transient int dexClassDefIndex; private transient volatile int dexTypeIndex;
        private transient int numReferenceInstanceFields; private transient int numReferenceStaticFields;
        private transient int objectSize; private transient int objectSizeAllocFastPath; private transient int primitiveType;
        private transient int referenceInstanceOffsets; private transient int status;
        private transient short copiedMethodsOffset; private transient short virtualMethodsOffset;
    }
    @SuppressWarnings("unused") static public class HAccessibleObject { private boolean override; }
    @SuppressWarnings("unused") static final public class HExecutable extends HAccessibleObject {
        private Class<?> declaringClass; private Class<?> declaringClassOfOverriddenMethod; private Object[] parameters;
        private long artMethod; private int accessFlags;
    }
    @SuppressWarnings("unused") public static class NeverCall {
        private static void a() {} private static void b() {} private static int s; private static int t; private int i; private int j;
    }

    /** HiddenApiBypass と同じ形: <clinit> で Unsafe を取り、MethodHandles を使い、失敗したら ExceptionInInitializerError */
    static class HAB {
        static Object unsafe; static long methodsOffset;
        static {
            try {
                unsafe = Class.forName("sun.misc.Unsafe").getDeclaredMethod("getUnsafe").invoke(null);
                methodsOffset = (Long) unsafe.getClass().getMethod("objectFieldOffset", Field.class).invoke(unsafe, HClass.class.getDeclaredField("methods"));
                Method mA = NeverCall.class.getDeclaredMethod("a");
                MethodHandle mh = MethodHandles.lookup().unreflect(mA);
            } catch (ReflectiveOperationException e) {
                throw new ExceptionInInitializerError(e);
            }
        }
        static String use() { return "unsafe=" + (unsafe != null); }
    }
    static void hab() {
        for (int i = 0; i < 2; i++) {
            try { Log.i("R", "RT hab" + i + " " + HAB.use()); }
            catch (Throwable e) { Log.i("R", "RT hab" + i + " threw " + e.getClass().getName() + (e.getCause() != null ? " / " + e.getCause().getClass().getName() : "")); }
        }
    }

    static Object U; static Class<?> UC;
    static long off(Class<?> c, String f) throws Exception {
        return (Long) UC.getMethod("objectFieldOffset", Field.class).invoke(U, c.getDeclaredField(f));
    }
    static long getLong(Object o, long off) throws Exception { return (Long) UC.getMethod("getLong", Object.class, long.class).invoke(U, o, off); }
    static void putLong(Object o, long off, long v) throws Exception { UC.getMethod("putLong", Object.class, long.class, long.class).invoke(U, o, off, v); }
    static Object getObject(Object o, long off) throws Exception { return UC.getMethod("getObject", Object.class, long.class).invoke(U, o, off); }
    static void putObject(Object o, long off, Object v) throws Exception { UC.getMethod("putObject", Object.class, long.class, Object.class).invoke(U, o, off, v); }
    static int getIntAddr(long addr) throws Exception { return (Integer) UC.getMethod("getInt", long.class).invoke(U, addr); }

    static void run() {
        try {
            UC = Class.forName("sun.misc.Unsafe");
            U = UC.getDeclaredMethod("getUnsafe").invoke(null);
            long methodOffset = off(HExecutable.class, "artMethod");
            long artOffset = off(HMethodHandle.class, "artFieldOrMethod");
            long infoOffset = off(HMethodHandleImpl.class, "info");
            long methodsOffset = off(HClass.class, "methods");
            long iFieldOffset = off(HClass.class, "iFields");
            long memberOffset = off(HHandleInfo.class, "member");
            Method mA = NeverCall.class.getDeclaredMethod("a"), mB = NeverCall.class.getDeclaredMethod("b");
            mA.setAccessible(true); mB.setAccessible(true);
            long aAddr = 0, bAddr = 0;
            MethodHandle mhA = null;
            try {
                mhA = MethodHandles.lookup().unreflect(mA);
                MethodHandle mhB = MethodHandles.lookup().unreflect(mB);
                aAddr = getLong(mhA, artOffset); bAddr = getLong(mhB, artOffset);
            } catch (Throwable e) { Log.i("R", "RT bypass unreflect fails (MethodHandle not supported) " + e.getClass().getSimpleName()); }
            long aMethods = getLong(NeverCall.class, methodsOffset);
            long iFields = getLong(NeverCall.class, iFieldOffset);
            long size = bAddr - aAddr, bias = aAddr - aMethods - size;
            Log.i("R", "RT bypass init ok");
            // getDeclaredMethods(VMRuntime) の始め
            long methods = getLong(Class.forName("dalvik.system.VMRuntime"), methodsOffset);
            int n = 0;
            if (methods != 0) {
                try {
                    n = getIntAddr(methods);
                    for (int i = 0; i < Math.min(n, 4) && mhA != null; i++) {
                        putLong(mhA, artOffset, methods + i * size + bias);
                        putObject(mhA, infoOffset, null);
                        try { MethodHandles.lookup().revealDirect(mhA); } catch (Throwable ignored) {}
                        Object info = getObject(mhA, infoOffset);
                        getObject(info, memberOffset);
                    }
                } catch (Throwable e) { Log.i("R", "RT bypass methods threw (ok) " + e.getClass().getSimpleName()); }
            }
            putLong(new NeverCall(), methodOffset, 1); putObject(new NeverCall(), 9999, null); getLong(new int[2], 999);
            Log.i("R", "RT bypass done");
        } catch (Throwable e) { Log.i("R", "RT bypass FAIL " + e); Log.i("S", Log.getStackTraceString(e)); }
    }
}
