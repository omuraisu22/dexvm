import java.io.File;
import java.lang.reflect.*;
import java.util.*;

/** dexvm.sys の「本物の係の代わり」のうち、まだ書いていない（abstract のままの）メソッドを並べる */
public class Missing {
    public static void main(String[] a) throws Exception {
        File dir = new File(a[0], "dexvm/sys");
        int total = 0;
        for (String f : new TreeSet<>(Arrays.asList(dir.list()))) {
            if (!f.endsWith(".class")) continue;
            String cn = "dexvm.sys." + f.substring(0, f.length() - 6);
            Class<?> c;
            try { c = Class.forName(cn, false, Missing.class.getClassLoader()); } catch (Throwable t) { if (a.length > 2) System.out.println("skip " + cn + " " + t); continue; }
            if (!Modifier.isAbstract(c.getModifiers()) || c.isInterface()) continue;
            List<String> miss = new ArrayList<>();
            for (Method m : c.getMethods()) if (Modifier.isAbstract(m.getModifiers())) {
                miss.add(m.getReturnType().getSimpleName() + " " + m.getName() + "(" + m.getParameterCount() + ")");
            }
            Collections.sort(miss);
            total += miss.size();
            System.out.println(cn.substring(10) + " " + miss.size());
            if (a.length > 1) for (String s : miss) System.out.println("    " + s);
        }
        System.out.println("total " + total);
    }
}
