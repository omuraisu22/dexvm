package str;

import java.util.Arrays;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class Str {
    static void p(Object o) { System.out.println(o); }
    public static void main(String[] args) {
        p(Arrays.toString("a,b,,c,,".split(",")));
        p(Arrays.toString("a,b,,c,,".split(",", -1)));
        p(Arrays.toString("a1b22c333".split("\\d+")));
        p(Arrays.toString("  hello   world  ".trim().split("\\s+")));
        p(Arrays.toString("a|b|c".split("\\|", 2)));
        p(Arrays.toString("abc".split("")));
        p(Arrays.toString("1.2.3".split("\\.")));
        p("2026-12-06".matches("\\d{4}-\\d{2}-\\d{2}") + " " + "x2026".matches("\\d+"));
        p("hello world".replaceAll("o", "0") + " " + "aaa".replaceAll("a*", "-") + " " + "abc".replaceAll("x*", "-"));
        p("John Smith".replaceAll("(\\w+) (\\w+)", "$2, $1"));
        p("a.b.c".replace(".", "::") + " " + "aXbXc".replaceFirst("X", "_"));
        p("[" + "  x ".strip() + "]" + "ab".repeat(3) + " " + "   ".isBlank() + " " + "Hello".compareToIgnoreCase("hello"));
        p("abcabc".lastIndexOf("bc") + " " + "abcabc".lastIndexOf("bc", 3) + " " + "abc".startsWith("bc", 1));
        p(new String("日本語".getBytes()) + " " + "日本語".getBytes().length);
        p(String.format("%d|%5d|%-5d|%05d|%,d|%+d", 42, 42, 42, 42, 1234567, 7));
        p(String.format("%.2f|%8.3f|%f|%.0f|%.1f|%,.2f", 3.14159, 2.5, 1.5, 2.5, 0.05, 12345.678));
        p(String.format("%s|%10s|%-10s|%S|%.3s", "hi", "right", "left", "up", "abcdef"));
        p(String.format("%x|%X|%08x|%o|%c|%b|%%|%e", 255, 255, -1, 8, 'A', true, 12345.678));
        p(String.format("%2$s %1$s", "world", "hello") + String.format("%n").length());
        p(String.format("%.2f %.2f %.2f %.3f", 1.005, 2.675, -0.001, 1e-4));
        Pattern pt = Pattern.compile("(?<key>\\w+)=(\\d+)");
        Matcher m = pt.matcher("a=1, bb=22, ccc=333");
        StringBuilder sb = new StringBuilder();
        while (m.find()) sb.append(m.group("key")).append(":").append(m.group(2)).append("@").append(m.start()).append(" ");
        p(sb);
        p(Pattern.compile("HELLO", Pattern.CASE_INSENSITIVE).matcher("say hello").find());
        p(Pattern.matches("[a-z&&[^aeiou]]+", "xyz") + " " + Pattern.matches("[^0-9]*", "abc1"));
        Matcher m2 = Pattern.compile("cat").matcher("one cat two cats");
        StringBuilder sb2 = new StringBuilder();
        while (m2.find()) m2.appendReplacement(sb2, "dog");
        m2.appendTail(sb2);
        p(sb2 + " " + "ab12cd".replaceAll("[a-z]+(?=\\d)", "#") + " " + "a1b2".replaceAll("(?i)[A-Z]", "*"));
        p("tel: 090-1234-5678".replaceAll("^.*?(\\d{3})-(\\d{4})-(\\d{4}).*$", "$1$2$3"));
        p(String.join(",", "x y  z".split(" ")));
    }
}
