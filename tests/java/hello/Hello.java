package hello;

public class Hello {
    public static void main(String[] args) {
        System.out.println("こんにちは、iPad の DexVM！");
        long t0 = System.nanoTime();
        int n = 0;
        for (int i = 2; i < 200000; i++) {
            boolean p = true;
            for (int j = 2; j * j <= i; j++) if (i % j == 0) { p = false; break; }
            if (p) n++;
        }
        long ms = (System.nanoTime() - t0) / 1000000;
        System.out.println("20 万までの素数: " + n + " 個（" + ms + " ミリ秒）");
    }
}
