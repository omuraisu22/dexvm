package com.example.regex2;
import java.util.*; import java.util.regex.*;
public class Cases {
  static final String[][] C = {
    {"(?<=(?:^|(?!:)\\W))(?:([0-5]?[0-9])[:：]\\s?)?([0-5]?[0-9])[:：]\\s?([0-5][0-9])(?!(?:[:：]\\s?[0-5]?[0-9]))", "watch 1:02:33 and 4:05, at x12:30 or (7:08)", "0"},
    {"(?<=\\$)\\d+", "cost $42 and 7", "0"}, {"(?<!\\$)\\b\\d+", "cost $42 and 7", "0"}, {"(?<=ab|c)x", "abx cx bx", "0"},
    {"(?<=a{1,3})b", "aaab b ab", "0"}, {"(?<!^)x", "xxx", "0"}, {"(?<=(a))b", "ab", "0"},
    {"\\p{L}+", "héllo мир 世界 42", "0"}, {"\\p{Lu}\\p{Ll}*", "Hello World ÉCOLE", "0"}, {"\\P{L}+", "ab12-cd", "0"},
    {"\\p{IsAlphabetic}+", "abc123def", "0"}, {"\\p{Alpha}+", "abc123def", "0"}, {"\\p{Digit}+", "abc123def", "0"},
    {"\\p{Punct}+", "a!?b..c", "0"}, {"\\p{Upper}\\p{Lower}+", "Abc DEF Ghi", "0"}, {"\\p{Space}+", "a \t b", "0"},
    {"\\p{XDigit}+", "0xFFg", "0"}, {"\\p{Alnum}+", "ab_12 c", "0"}, {"\\p{javaLowerCase}+", "abCd", "0"},
    {"\\p{InGreek}+", "abc αβγ", "0"}, {"\\p{IsLatin}+", "abc αβγ é", "0"}, {"\\p{IsHan}+", "abc 漢字 かな", "0"},
    {"\\p{InHiragana}+", "漢字かなカナ", "0"}, {"\\p{script=Katakana}+", "漢字かなカナ", "0"}, {"\\p{N}+", "a١٢3", "0"},
    {"\\p{So}", "a☃b", "0"}, {"\\p{Emoji}", "a😀b", "0"}, {"[\\p{L}&&[^a-z]]+", "abcDEFé", "0"},
    {"\\x41\\x{1F600}", "A😀", "0"}, {"[\\x{1F600}-\\x{1F64F}]+", "hi 😀😃 x", "0"}, {".", "😀", "0"}, {"..", "😀a", "0"},
    {"[^a]", "😀", "0"}, {"\\uD83D\\uDE00", "x😀", "0"}, {"[\\uD800\\uDC00-\\uDBFF\\uDFFF]", "a😀", "0"},
    {"\\h+", "a \t b", "0"}, {"\\v", "a\nb", "0"}, {"a\\Rb", "a\r\nb", "0"}, {"\\G\\d", "12a3", "0"},
    {"(?x) a  b # comment\n c", "abc", "0"}, {"(?x)[ ]a", " a", "0"}, {"(?u)(?i)é", "É", "0"}, {"(?i)straße", "STRASSE straße", "0"},
    {"(?i:a)b", "Ab AB", "0"}, {"a(?i)b|c", "aB C c", "0"}, {"(?s).+", "a\nb", "0"}, {"(?m)^b", "a\nb", "0"},
    {"\\cA", "\u0001", "0"}, {"\\a\\e", "\u0007\u001b", "0"}, {"\\0101", "A", "0"}, {"\\k<n>", "x", "E"}, {"(?<n>a)\\k<n>", "aa", "0"},
    {"[a-c[x-z]]+", "abxzq", "0"}, {"[a-z&&[def]]+", "adef", "0"}, {"[a-z&&def]+", "adef", "0"}, {"[\\w&&[^\\d]]+", "ab12c", "0"},
    {"[\\Q]\\E]", "]", "0"}, {"\\Qa.b\\E+", "a.bb", "0"}, {"[\\p{Lu}\\d]+", "aB1C", "0"}, {"\\b\\w+\\b", "héllo wörld", "0"},
    {"(?U)\\w+", "héllo", "0"}, {"(?U)\\d", "٣", "0"}, {"a{,3}", "a{,3}", "0"}, {"x*+x", "xxx", "N"}, {"(a|ab)(c|bcd)(d*)", "abcd", "0"},
    {"(a)|(b)", "b", "0"}, {"(?:a*)*b", "aaab", "0"}, {"(a*)+$", "aaa", "0"}, {"\\Z", "ab\n", "0"}, {"\\z", "ab\n", "0"},
    {"[\\s\\S]", "\n", "0"}, {"(?<=\\d{2,})x", "1x 12x 123x", "0"}, {"(?<=\\w+)x", "ax", "E"}, {"(?<!a.)b", "axb cb", "0"},
    {"a)", "a", "E"}, {"(a", "a", "E"}, {"[a", "a", "E"}, {"*a", "a", "E"}, {"\\p{Bogus}", "a", "E"}, {"a{2,1}", "a", "E"},
  };
  public static List<String> run() {
    List<String> out = new ArrayList<>();
    for (int k = 0; k < C.length; k++) {
      String[] c = C[k];
      StringBuilder b = new StringBuilder(k + ": ");
      try {
        Matcher m = Pattern.compile(c[0]).matcher(c[1]);
        int n = 0;
        while (m.find() && n++ < 20) {
          b.append('[').append(m.start()).append(',').append(m.end()).append(' ').append(esc(m.group()));
          for (int g = 1; g <= m.groupCount(); g++) b.append(" g").append(g).append('=').append(m.group(g) == null ? "-" : esc(m.group(g)));
          b.append(']');
        }
        if (n == 0) b.append("none");
      } catch (PatternSyntaxException e) { b.append("SYNTAX"); }
      catch (Throwable e) { b.append("THROW ").append(e.getClass().getSimpleName()); }
      out.add(b.toString());
    }
    // String.split・replaceAll・matches
    out.add("split " + Arrays.toString("a1b22c333".split("(?<=\\d)(?=\\D)")));
    out.add("repl " + "John Smith".replaceAll("(?<first>\\w+) (?<last>\\w+)", "${last}, ${first}"));
    out.add("matches " + "2024-01-02".matches("\\d{4}-\\d\\d-\\d\\d"));
    out.add("quote " + Pattern.matches(Pattern.quote("a.b*"), "a.b*"));
    out.add("flags " + Pattern.compile("A B", Pattern.CASE_INSENSITIVE | Pattern.COMMENTS).matcher("ab").matches());
    out.add("literal " + Pattern.compile("a.b", Pattern.LITERAL).matcher("a.b").matches());
    out.add("hitEnd " + hitEnd());
    out.add("region " + region());
    return out;
  }
  static String hitEnd() { Matcher m = Pattern.compile("abc").matcher("ab"); m.find(); return String.valueOf(m.hitEnd()); }
  static String region() { Matcher m = Pattern.compile("^b").matcher("abc"); m.region(1, 3); return m.find() + " " + m.start(); }
  static String esc(String s) { StringBuilder b = new StringBuilder(); for (char ch : s.toCharArray()) { if (ch < 32 || ch > 126) b.append(String.format("\\u%04x", (int) ch)); else b.append(ch); } return b.toString(); }
}
