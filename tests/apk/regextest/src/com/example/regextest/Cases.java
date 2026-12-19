package com.example.regextest;
import java.util.*; import java.util.regex.*;
public class Cases {
  static String show(Matcher m) { StringBuilder b = new StringBuilder(); int n = 0;
    while (m.find() && n++ < 6) { b.append('[').append(m.start()).append(',').append(m.end()); for (int g = 1; g <= m.groupCount(); g++) b.append(' ').append(m.group(g) == null ? "null" : (m.group(g).length() > 20 ? "len" + m.group(g).length() : m.group(g))); b.append(']'); }
    return b.toString(); }
  static String f(String re, String s) { return show(Pattern.compile(re).matcher(s)); }
  static String fi(String re, String s) { return show(Pattern.compile(re, Pattern.CASE_INSENSITIVE).matcher(s)); }
  public static List<String> run() {
    List<String> o = new ArrayList<>();
    StringBuilder big = new StringBuilder("#EXTM3U\n#EXT-X-DEFINE:NAME=\"x\",VALUE=\"y\"\n");
    for (int i = 0; i < 4000; i++) big.append("#EXTINF:5.0,\nhttps://example.invalid/seg/").append(i).append("/{$x}/a.ts?k=").append(i * 7).append('\n');
    String hls = big.toString();
    StringBuilder ab = new StringBuilder(); for (int i = 0; i < 100000; i++) ab.append(i % 3 == 0 ? 'a' : 'b'); String abs = ab.toString();
    StringBuilder csv = new StringBuilder(); for (int i = 0; i < 20000; i++) csv.append("f").append(i).append(','); String csvs = csv.toString();
    o.add("hls1 " + f("\\{\\$([a-zA-Z0-9\\-._]+)\\}", hls));
    o.add("hls2 " + f("#EXTINF:([\\d\\.]+)\\b", hls));
    o.add("hls3 " + f("(?s)#EXTM3U(.*)$", hls));
    o.add("hls4 " + f("(?:.|\\n)*", hls));
    o.add("hls5 " + f("NAME=\"(.+?)\"", hls));
    o.add("hls6 " + f("VALUE=\"(.+)\"", hls));
    o.add("ab1 " + f("(?:a|b)+", abs));
    o.add("ab2 " + f("(a|b)+$", abs));
    o.add("ab3 " + f("(ab?)*", abs));
    o.add("ab4 " + f("(?:[ab]{3})+?b", abs));
    o.add("csv1 " + f("(?:[^,]*,)*", csvs));
    o.add("csv2 " + f("([^,]*),", csvs));
    o.add("split " + Arrays.asList("a,b,,c,,".split(",")) + Arrays.asList("a1b22c333d".split("\\d+")) + Arrays.asList(" x  y ".split("\\s+")) + Arrays.asList("abc".split("")));
    o.add("splitbig " + hls.split("\n").length + " " + csvs.split(",").length);
    o.add("repl " + "2024-01-15 and 1999-12-31".replaceAll("(\\d+)-(\\d+)-(\\d+)", "$3/$2/$1") + " " + "aaa".replaceAll("a*", "X") + " " + "Hello World".replaceFirst("(?<w>o\\w*)", "[${w}]"));
    o.add("replbig " + hls.replaceAll("\\{\\$x\\}", "Z").length());
    o.add("lazy " + f("a{2,4}?", "aaaaaaa") + f("<.+?>", "<a><bb><ccc>") + f("x*?y", "xxxy"));
    o.add("count " + f("\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}", "ip 192.168.0.1 and 10.0.0.255x") + f("(ab){2}", "abababab") + f("(?:ab){2,}", "ababababx"));
    o.add("back " + f("(\\w)\\1", "hello bookkeeper") + f("(a+)b\\1", "aaabaaa aabaa") + fi("(A)\\1", "aA Aa"));
    o.add("look " + f("\\w+(?=@)", "me@x you@y") + f("\\b(?!the\\b)\\w+", "the cat the dog") + f("(?=(\\d\\d))", "1234"));
    o.add("anch " + f("^\\s*$", "   ") + f("^ab|cd$", "abxcd") + f("\\Bb\\B", "abc b ab"));
    o.add("ci " + fi("hello", "HeLLo hello") + fi("[a-c]+", "xABCcbaY") + f("(?i)ok", "OK ok"));
    o.add("empty " + f("(a*)*b", "aaab") + f("(a*)+", "b") + f("(a|)*c", "aac") + f("()", "ab"));
    o.add("named " + f("(?<user>\\w+)@(?<host>[\\w.]+)", "x a@b.c y d@e"));
    o.add("quote " + f("\\Q.*\\E", "a.*b") + f("[\\d&&[^5]]+", "123456789"));
    o.add("nested " + f("((a)(b(c)?))+", "abcab") + f("(?:(\\d)|(x))+", "1x2"));
    o.add("matches " + "abc123".matches("[a-z]+\\d+") + " " + "abc".matches("ab") + " " + hls.matches("(?s)#EXTM3U.*\\n") + " " + abs.matches("[ab]*"));
    o.add("alt " + f("cat|category|dog", "category dog") + f("(a|ab)(c|bcd)(d*)", "abcd"));
    o.add("dot " + f("a.c", "abc a\nc") + f("(?s)a.c", "a\nc"));
    o.add("atomic " + f("^/(?>(?>\\.\\.?/)+)", "/../a/./b") + f("a(?>bc|b)c", "abcc abc") + f("(?>a+)b", "aaab aaa") + f("x(?>(y)|z)+", "xyzyq"));
    o.add("poss " + f("a*+a", "aaa") + f("a++b", "aaab") + f("\\d?+5", "55 5") + f("[^\"]*+\"", "abc\" x\"") + f("(ab)*+c", "ababc abab"));
    return o;
  }
  public static void main(String[] a) { for (String s : run()) System.out.println(s); }
}
