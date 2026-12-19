package t;

public class Main {
    interface Shape { double area(); default String kind() { return "shape"; } }
    static abstract class Base implements Shape {
        final String name;
        Base(String n) { name = n; }
        public String toString() { return name + "(" + kind() + ", area=" + area() + ")"; }
    }
    static class Rect extends Base {
        int w, h;
        Rect(int w, int h) { super("Rect"); this.w = w; this.h = h; }
        public double area() { return w * h; }
    }
    static class Circle extends Base {
        double r;
        Circle(double r) { super("Circle"); this.r = r; }
        public double area() { return Math.PI * r * r; }
        public String kind() { return "round"; }
    }
    enum Color { RED, GREEN, BLUE }
    static class MyEx extends RuntimeException { MyEx(String m) { super(m); } }

    static int fib(int n) { return n < 2 ? n : fib(n - 1) + fib(n - 2); }
    static long counter = 10_000_000_000L;
    static final String GREETING = "こんにちは";

    public static void main(String[] args) {
        System.out.println(GREETING + "、DexVM！");
        Shape[] shapes = { new Rect(3, 4), new Circle(1.5) };
        for (Shape s : shapes) System.out.println(s);
        System.out.println("fib(20) = " + fib(20));
        // 配列とループ
        boolean[] composite = new boolean[100];
        StringBuilder sb = new StringBuilder();
        for (int i = 2; i < 100; i++) {
            if (composite[i]) continue;
            sb.append(i).append(' ');
            for (int j = i * i; j < 100; j += i) composite[j] = true;
        }
        System.out.println("素数: " + sb.toString().trim());
        int[] data = {5, 3, 9, 1, 7};
        java.util.Arrays.toString(new int[0]).length();
    }
}
