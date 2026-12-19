package dexvm.cs;

import java.nio.ByteBuffer;
import java.nio.CharBuffer;
import java.nio.charset.Charset;
import java.nio.charset.CharsetDecoder;
import java.nio.charset.CharsetEncoder;
import java.nio.charset.CoderResult;

/** UTF-8・UTF-16・ISO-8859-1・US-ASCII（Java だけで書いたもの） */
public final class SimpleCharset extends Charset {
    static final int UTF8 = 0, LATIN1 = 1, ASCII = 2, U16BE = 3, U16LE = 4, U16 = 5;
    public static final String[] NAMES = {"UTF-8", "ISO-8859-1", "US-ASCII", "UTF-16BE", "UTF-16LE", "UTF-16"};
    private static final String[][] ALIASES = {
        {"UTF8", "unicode-1-1-utf-8"},
        {"ISO8859_1", "ISO8859-1", "ISO_8859_1", "latin1", "l1", "8859_1", "ISO-LATIN-1", "cp819", "IBM819", "csISOLatin1"},
        {"ASCII", "US_ASCII", "ascii7", "646", "iso-ir-6", "csASCII", "ANSI_X3.4-1968", "ISO646-US", "us", "cp367"},
        {"UTF_16BE", "UnicodeBigUnmarked", "X-UTF-16BE"},
        {"UTF_16LE", "UnicodeLittleUnmarked", "X-UTF-16LE"},
        {"UTF_16", "utf16", "UnicodeBig", "unicode"},
    };
    private static final SimpleCharset[] ALL = new SimpleCharset[6];
    final int kind;

    private SimpleCharset(int k) { super(NAMES[k], ALIASES[k]); kind = k; }

    /** 名前の比べ方は本物の Android（ICU の ucnv_compareNames）に合わせる:
     *  大文字小文字・英数字以外（- _ 空白 . など）を見ない。数字の頭の 0 も見ない（"UTF_8"・"utf8"・"ISO_8859-01" が通る） */
    static String key(String s) {
        StringBuilder b = new StringBuilder(s.length());
        boolean afterDigit = false;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c >= 'A' && c <= 'Z') c = (char) (c + 32);
            if ((c >= 'a' && c <= 'z')) { b.append(c); afterDigit = false; }
            else if (c >= '0' && c <= '9') {
                if (c == '0' && !afterDigit && i + 1 < s.length() && Character.isDigit(s.charAt(i + 1))) continue;
                b.append(c); afterDigit = true;
            } else afterDigit = false;
        }
        return b.toString();
    }

    public static synchronized Charset forName(String name) {
        if (name == null) return null;
        String want = key(name);
        if (want.isEmpty()) return null;
        for (int k = 0; k < NAMES.length; k++) {
            boolean hit = key(NAMES[k]).equals(want);
            for (String a : ALIASES[k]) if (key(a).equals(want)) hit = true;
            if (hit) {
                if (ALL[k] == null) ALL[k] = new SimpleCharset(k);
                return ALL[k];
            }
        }
        return null;
    }

    @Override public boolean contains(Charset cs) {
        if (!(cs instanceof SimpleCharset)) return false;
        int o = ((SimpleCharset) cs).kind;
        if (kind == UTF8 || kind >= U16BE) return true;
        if (kind == LATIN1) return o == LATIN1 || o == ASCII;
        return o == ASCII;
    }
    @Override public CharsetDecoder newDecoder() { return new Dec(this); }
    @Override public CharsetEncoder newEncoder() {
        return kind >= U16BE ? new Enc(this, 2f, kind == U16 ? 4f : 2f, kind == U16LE ? new byte[]{(byte) 0xfd, (byte) 0xff} : new byte[]{(byte) 0xff, (byte) 0xfd})
                             : new Enc(this, kind == UTF8 ? 1.1f : 1f, kind == UTF8 ? 3f : 1f, new byte[]{'?'});
    }

    static final class Dec extends CharsetDecoder {
        final int kind;
        boolean little, sawBom;
        Dec(SimpleCharset cs) { super(cs, 1f, cs.kind == UTF8 ? 1f : 1f); kind = cs.kind; little = kind == U16LE; }
        @Override protected void implReset() { sawBom = false; little = kind == U16LE; }
        @Override protected CoderResult decodeLoop(ByteBuffer in, CharBuffer out) {
            while (in.hasRemaining()) {
                int p = in.position();
                int b = in.get(p) & 255;
                if (kind == LATIN1 || kind == ASCII) {
                    if (kind == ASCII && b >= 0x80) return CoderResult.malformedForLength(1);
                    if (!out.hasRemaining()) return CoderResult.OVERFLOW;
                    out.put((char) b); in.position(p + 1); continue;
                }
                if (kind >= U16BE) {
                    if (in.remaining() < 2) return CoderResult.UNDERFLOW;
                    int b1 = in.get(p + 1) & 255;
                    if (kind == U16 && !sawBom) {
                        sawBom = true;
                        if (b == 0xfe && b1 == 0xff) { little = false; in.position(p + 2); continue; }
                        if (b == 0xff && b1 == 0xfe) { little = true; in.position(p + 2); continue; }
                    }
                    char c = (char) (little ? (b1 << 8 | b) : (b << 8 | b1));
                    if (Character.isHighSurrogate(c)) {
                        if (in.remaining() < 4) return CoderResult.UNDERFLOW;
                        int b2 = in.get(p + 2) & 255, b3 = in.get(p + 3) & 255;
                        char d = (char) (little ? (b3 << 8 | b2) : (b2 << 8 | b3));
                        if (!Character.isLowSurrogate(d)) return CoderResult.malformedForLength(2);
                        if (out.remaining() < 2) return CoderResult.OVERFLOW;
                        out.put(c); out.put(d); in.position(p + 4); continue;
                    }
                    if (Character.isLowSurrogate(c)) return CoderResult.malformedForLength(2);
                    if (!out.hasRemaining()) return CoderResult.OVERFLOW;
                    out.put(c); in.position(p + 2); continue;
                }
                // UTF-8
                if (b < 0x80) {
                    if (!out.hasRemaining()) return CoderResult.OVERFLOW;
                    out.put((char) b); in.position(p + 1); continue;
                }
                int n, cp, min;
                if (b >= 0xc2 && b <= 0xdf) { n = 2; cp = b & 0x1f; min = 0x80; }
                else if (b >= 0xe0 && b <= 0xef) { n = 3; cp = b & 0x0f; min = 0x800; }
                else if (b >= 0xf0 && b <= 0xf4) { n = 4; cp = b & 0x07; min = 0x10000; }
                else return CoderResult.malformedForLength(1);
                if (in.remaining() < n) {
                    // 途中までが正しければ、続きを待つ
                    for (int i = 1; i < in.remaining(); i++) if ((in.get(p + i) & 0xc0) != 0x80) return CoderResult.malformedForLength(i);
                    return CoderResult.UNDERFLOW;
                }
                for (int i = 1; i < n; i++) {
                    int x = in.get(p + i) & 255;
                    if ((x & 0xc0) != 0x80) return CoderResult.malformedForLength(i);
                    cp = cp << 6 | (x & 0x3f);
                }
                if (cp < min || cp > 0x10ffff || (cp >= 0xd800 && cp <= 0xdfff)) return CoderResult.malformedForLength(1);
                if (cp >= 0x10000) {
                    if (out.remaining() < 2) return CoderResult.OVERFLOW;
                    out.put(Character.highSurrogate(cp)); out.put(Character.lowSurrogate(cp));
                } else {
                    if (!out.hasRemaining()) return CoderResult.OVERFLOW;
                    out.put((char) cp);
                }
                in.position(p + n);
            }
            return CoderResult.UNDERFLOW;
        }
    }

    static final class Enc extends CharsetEncoder {
        final int kind;
        boolean wroteBom;
        Enc(SimpleCharset cs, float avg, float max, byte[] rep) { super(cs, avg, max, rep); kind = cs.kind; }
        @Override protected void implReset() { wroteBom = false; }
        @Override public boolean canEncode(char c) {
            if (kind == ASCII) return c < 0x80;
            if (kind == LATIN1) return c < 0x100;
            return !Character.isSurrogate(c);
        }
        @Override protected CoderResult encodeLoop(CharBuffer in, ByteBuffer out) {
            while (in.hasRemaining()) {
                int p = in.position();
                char c = in.get(p);
                if (kind == ASCII || kind == LATIN1) {
                    if (c >= (kind == ASCII ? 0x80 : 0x100)) {
                        if (Character.isHighSurrogate(c) && in.remaining() >= 2 && Character.isLowSurrogate(in.get(p + 1))) return CoderResult.unmappableForLength(2);
                        return Character.isSurrogate(c) ? CoderResult.malformedForLength(1) : CoderResult.unmappableForLength(1);
                    }
                    if (!out.hasRemaining()) return CoderResult.OVERFLOW;
                    out.put((byte) c); in.position(p + 1); continue;
                }
                int cp = c, used = 1;
                if (Character.isHighSurrogate(c)) {
                    if (in.remaining() < 2) return CoderResult.UNDERFLOW;
                    char d = in.get(p + 1);
                    if (!Character.isLowSurrogate(d)) return CoderResult.malformedForLength(1);
                    cp = Character.toCodePoint(c, d); used = 2;
                } else if (Character.isLowSurrogate(c)) return CoderResult.malformedForLength(1);
                if (kind >= U16BE) {
                    if (kind == U16 && !wroteBom) {
                        if (out.remaining() < 2) return CoderResult.OVERFLOW;
                        out.put((byte) 0xfe); out.put((byte) 0xff); wroteBom = true;
                    }
                    if (out.remaining() < 2 * used) return CoderResult.OVERFLOW;
                    for (int i = 0; i < used; i++) {
                        char x = in.get(p + i);
                        if (kind == U16LE) { out.put((byte) x); out.put((byte) (x >> 8)); }
                        else { out.put((byte) (x >> 8)); out.put((byte) x); }
                    }
                    in.position(p + used); continue;
                }
                int n = cp < 0x80 ? 1 : cp < 0x800 ? 2 : cp < 0x10000 ? 3 : 4;
                if (out.remaining() < n) return CoderResult.OVERFLOW;
                switch (n) {
                    case 1: out.put((byte) cp); break;
                    case 2: out.put((byte) (0xc0 | cp >> 6)); out.put((byte) (0x80 | cp & 0x3f)); break;
                    case 3: out.put((byte) (0xe0 | cp >> 12)); out.put((byte) (0x80 | cp >> 6 & 0x3f)); out.put((byte) (0x80 | cp & 0x3f)); break;
                    default: out.put((byte) (0xf0 | cp >> 18)); out.put((byte) (0x80 | cp >> 12 & 0x3f)); out.put((byte) (0x80 | cp >> 6 & 0x3f)); out.put((byte) (0x80 | cp & 0x3f));
                }
                in.position(p + used);
            }
            return CoderResult.UNDERFLOW;
        }
    }
}
