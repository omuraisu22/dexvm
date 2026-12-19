package t;

public class Main2 {
    enum Color { RED, GREEN, BLUE }
    static class MyEx extends RuntimeException { MyEx(String m) { super(m); } }
    static long counter = 10_000_000_000L;

    static String day(int d) {
        switch (d) { case 0: return "日"; case 1: return "月"; case 2: return "火"; case 100: return "百"; default: return "?"; }
    }
    static int str(String s) {
        switch (s) { case "apple": return 1; case "banana": return 2; default: return 0; }
    }
    public static void main(String[] args) {
        int[] data = {5, 3, 9, 1, 7};
        for (int i = 0; i < data.length; i++)
            for (int j = 0; j + 1 < data.length - i; j++)
                if (data[j] > data[j + 1]) { int t = data[j]; data[j] = data[j + 1]; data[j + 1] = t; }
        StringBuilder sb = new StringBuilder();
        for (int x : data) sb.append(x).append(",");
        System.out.println("並べ替え: " + sb);
        for (Color c : Color.values()) System.out.print(c + "=" + c.ordinal() + " ");
        System.out.println(Color.valueOf("GREEN"));
        System.out.println(day(1) + day(2) + day(100) + day(5) + " " + str("banana") + str("x"));
        try { int z = 0; System.out.println(10 / z); } catch (ArithmeticException e) { System.out.println("つかまえた: " + e); }
        try { throw new MyEx("自作の例外"); } catch (RuntimeException e) { System.out.println("つかまえた: " + e.getMessage() + " " + (e instanceof MyEx)); }
        finally { System.out.println("finally"); }
        try { int[] a = new int[2]; a[5] = 1; } catch (ArrayIndexOutOfBoundsException e) { System.out.println(e); }
        try { Object o = "x"; Integer i = (Integer) o; } catch (ClassCastException e) { System.out.println(e.getMessage()); }
        String s = null;
        try { s.length(); } catch (NullPointerException e) { System.out.println("NPE"); }
        long big = counter * 3 + 7;
        System.out.println("long: " + big + " " + (big >> 3) + " " + (-big >>> 60) + " " + Long.MAX_VALUE);
        double d = 1.0 / 3; float f = 2.5f;
        System.out.println("double: " + d + " " + (d * 3e10) + " " + 1e-5 + " " + 100.0 + " float: " + f + " " + (int) 3.99 + " " + (int) Double.NaN + " " + (long) -1e30);
        System.out.println("char: " + (char) ('A' + 2) + " " + (int) 'あ' + " byte: " + (byte) 200 + " short: " + (short) 70000);
        Integer boxed = 1234; Object o = boxed;
        System.out.println("box: " + o + " " + o.equals(1234) + " " + Integer.parseInt("-42") + " " + Integer.toHexString(255));
        int[][] grid = new int[3][4];
        grid[2][3] = 9;
        System.out.println("2次元: " + grid.length + "x" + grid[0].length + " " + grid[2][3]);
        Runnable r = () -> System.out.println("ラムダ OK");
        r.run();
        int sum = 0;
        for (int i = 0; i < 3_000_000; i++) { sum += i % 7 * (i & 3); }
        System.out.println("合計: " + sum);
        System.out.println("hash: " + "hello".hashCode() + " " + "Hello".compareTo("Help") + " " + "abcdef".substring(2, 4) + " " + "a,b".indexOf(','));
    }
}
