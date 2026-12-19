import java.io.*;
import java.util.*;

/** 直列化の試験: 物を ObjectOutputStream で書いて、ObjectInputStream で読み戻す */
public class Ser {
    static class Base { int baseField = 7; Base() {} }
    static class Item extends Base implements Serializable {
        private static final long serialVersionUID = 1L;
        String name; int count; long big; double d; boolean flag; int[] arr; List<String> tags; transient int skip = 5;
        Item(String n, int c) { name = n; count = c; big = 1L << 40; d = 1.5; flag = true; arr = new int[]{1, 2, 3}; tags = new ArrayList<>(Arrays.asList("a", "b")); skip = 9; }
        @Override public String toString() { return name + "/" + count + "/" + big + "/" + d + "/" + flag + "/" + Arrays.toString(arr) + "/" + tags + "/skip=" + skip + "/base=" + baseField; }
    }
    static class Custom implements Serializable {
        int x;
        Custom(int x) { this.x = x; }
        private void writeObject(ObjectOutputStream o) throws IOException { o.defaultWriteObject(); o.writeInt(x * 10); }
        private void readObject(ObjectInputStream i) throws IOException, ClassNotFoundException { i.defaultReadObject(); x = i.readInt() + 1; }
        @Override public String toString() { return "Custom" + x; }
    }
    enum Color { RED, GREEN }
    public static void main(String[] a) throws Exception {
        if (true) {
            java.lang.reflect.Constructor<?> k = Base.class.getDeclaredConstructor((Class<?>[]) null);
            System.out.println("mods " + k.getModifiers() + " loaders " + (Item.class.getClassLoader() == Base.class.getClassLoader()) + " pkg " + Item.class.getPackageName() + "|" + Base.class.getPackageName());
            System.out.println("osc " + ObjectStreamClass.lookup(Item.class));
        }
        ArrayList<Object> list = new ArrayList<>();
        list.add(new Item("abc", 3)); list.add(new Custom(4)); list.add(Color.GREEN); list.add("str"); list.add(42);
        HashMap<String, Integer> m = new HashMap<>(); m.put("k", 1); list.add(m);
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        ObjectOutputStream oo = new ObjectOutputStream(bo);
        oo.writeObject(list); oo.close();
        System.out.println("bytes " + bo.size());
        ObjectInputStream oi = new ObjectInputStream(new ByteArrayInputStream(bo.toByteArray()));
        Object back = oi.readObject();
        System.out.println("back " + back);
    }
}
