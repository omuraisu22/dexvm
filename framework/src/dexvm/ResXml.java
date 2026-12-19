package dexvm;

import android.content.res.XmlResourceParser;
import java.io.InputStream;
import java.io.Reader;
import org.xmlpull.v1.XmlPullParser;
import org.xmlpull.v1.XmlPullParserException;

/** リソースの XML を読む（XmlResourceParser = XmlPullParser + AttributeSet）。中身は Swift から一度にもらう */
public final class ResXml implements XmlResourceParser {
    final int[] ev; final String[] names; final int[] aStart, aCount;
    final String[] an, ans, astr; final int[] aid, at, ad, ares, aunit;
    private int pos = -1, depth = 0, type = START_DOCUMENT;

    public ResXml(int kind, int id) {
        Object[] o = Host.xmlData(kind, id);
        ev = (int[]) o[0]; names = (String[]) o[1]; aStart = (int[]) o[2]; aCount = (int[]) o[3];
        an = (String[]) o[4]; ans = (String[]) o[5]; astr = (String[]) o[6]; aid = (int[]) o[7];
        at = (int[]) o[8]; ad = (int[]) o[9]; ares = (int[]) o[10]; aunit = (int[]) o[11];
    }

    /** レイアウトの要素 1 つぶん（始まりのタグに立った状態） */
    public static ResXml forElement(int index) {
        ResXml x = new ResXml(1, index);
        try { x.next(); } catch (Exception e) {}
        return x;
    }

    // MARK: XmlPullParser
    public int next() throws XmlPullParserException {
        if (type == END_DOCUMENT) return type;
        if (type == END_TAG) depth--;
        pos++;
        if (pos >= ev.length) { type = END_DOCUMENT; return type; }
        type = ev[pos];
        if (type == START_TAG) depth++;
        return type;
    }
    public int nextToken() throws XmlPullParserException { return next(); }
    public int nextTag() throws XmlPullParserException {
        int t = next();
        if (t == TEXT && isWhitespace()) t = next();
        if (t != START_TAG && t != END_TAG) throw new XmlPullParserException("expected start or end tag", this, null);
        return t;
    }
    public String nextText() throws XmlPullParserException {
        if (type != START_TAG) throw new XmlPullParserException("parser must be on START_TAG", this, null);
        int t = next();
        if (t == TEXT) { String s = getText(); next(); return s; }
        return "";
    }
    public void require(int t, String ns, String name) throws XmlPullParserException {
        if (t != type || (name != null && !name.equals(getName()))) throw new XmlPullParserException("expected " + TYPES[t] + " " + name, this, null);
    }
    public int getEventType() { return type; }
    public int getDepth() { return depth; }
    public String getName() { return type == START_TAG || type == END_TAG ? names[pos] : null; }
    public String getText() { return type == TEXT ? names[pos] : null; }
    public char[] getTextCharacters(int[] hs) {
        String t = getText(); if (t == null) { hs[0] = -1; hs[1] = -1; return null; }
        hs[0] = 0; hs[1] = t.length(); return t.toCharArray();
    }
    public boolean isWhitespace() { String t = getText(); return t != null && t.trim().isEmpty(); }
    public boolean isEmptyElementTag() { return false; }
    public String getNamespace() { return ""; }
    public String getPrefix() { return null; }
    public String getNamespace(String prefix) { return null; }
    public int getNamespaceCount(int d) { return 0; }
    public String getNamespacePrefix(int i) { return null; }
    public String getNamespaceUri(int i) { return null; }
    public int getLineNumber() { return pos; }
    public int getColumnNumber() { return -1; }
    public String getPositionDescription() { return "Binary XML file line #" + pos; }
    public String getInputEncoding() { return "utf-8"; }
    public boolean getFeature(String n) { return false; }
    public void setFeature(String n, boolean v) {}
    public Object getProperty(String n) { return null; }
    public void setProperty(String n, Object v) {}
    public void setInput(Reader r) throws XmlPullParserException { throw new XmlPullParserException("setInput not supported"); }
    public void setInput(InputStream i, String e) throws XmlPullParserException { throw new XmlPullParserException("setInput not supported"); }
    public void defineEntityReplacementText(String a, String b) {}
    public void close() {}

    // MARK: 属性（いまの始まりのタグの）
    private int base() { return type == START_TAG ? aStart[pos] : 0; }
    public int getAttributeCount() { return type == START_TAG ? aCount[pos] : -1; }
    public String getAttributeName(int i) { return an[base() + i]; }
    public String getAttributeNamespace(int i) { return ans[base() + i]; }
    public String getAttributePrefix(int i) { return null; }
    public String getAttributeType(int i) { return "CDATA"; }
    public boolean isAttributeDefault(int i) { return false; }
    public String getAttributeValue(int i) { return astr[base() + i]; }
    public int getAttributeNameResource(int i) { return aid[base() + i]; }
    /** 型・中身など（Styles が使う） */
    public int typeAt(int i) { return at[base() + i]; }
    public int dataAt(int i) { return ad[base() + i]; }
    public int resAt(int i) { return ares[base() + i]; }
    public int unitAt(int i) { return aunit[base() + i]; }
    public int indexOfRes(int id) {
        int n = getAttributeCount();
        for (int i = 0; i < n; i++) if (aid[base() + i] == id) return i;
        return -1;
    }
    private int find(String ns, String name) {
        int n = getAttributeCount();
        for (int i = 0; i < n; i++) {
            if (!an[base() + i].equals(name)) continue;
            if (ns == null || ns.equals(ans[base() + i])) return i;
        }
        return -1;
    }
    public String getAttributeValue(String ns, String name) { int i = find(ns, name); return i < 0 ? null : getAttributeValue(i); }
    public int getAttributeListValue(String ns, String name, String[] opts, int def) { int i = find(ns, name); return i < 0 ? def : getAttributeListValue(i, opts, def); }
    public boolean getAttributeBooleanValue(String ns, String name, boolean def) { int i = find(ns, name); return i < 0 ? def : getAttributeBooleanValue(i, def); }
    public int getAttributeResourceValue(String ns, String name, int def) { int i = find(ns, name); return i < 0 ? def : getAttributeResourceValue(i, def); }
    public int getAttributeIntValue(String ns, String name, int def) { int i = find(ns, name); return i < 0 ? def : getAttributeIntValue(i, def); }
    public int getAttributeUnsignedIntValue(String ns, String name, int def) { int i = find(ns, name); return i < 0 ? def : getAttributeUnsignedIntValue(i, def); }
    public float getAttributeFloatValue(String ns, String name, float def) { int i = find(ns, name); return i < 0 ? def : getAttributeFloatValue(i, def); }
    public int getAttributeListValue(int i, String[] opts, int def) {
        String v = getAttributeValue(i);
        for (int k = 0; opts != null && k < opts.length; k++) if (opts[k].equals(v)) return k;
        return def;
    }
    public boolean getAttributeBooleanValue(int i, boolean def) {
        int t = typeAt(i);
        if (t >= 0x10 && t <= 0x1f) return dataAt(i) != 0;
        if (t == 3) return "true".equalsIgnoreCase(getAttributeValue(i));
        return def;
    }
    public int getAttributeResourceValue(int i, int def) { return typeAt(i) == 1 ? dataAt(i) : def; }
    public int getAttributeIntValue(int i, int def) {
        int t = typeAt(i);
        if (t >= 0x10 && t <= 0x1f) return dataAt(i);
        if (t == 3) { try { return Integer.decode(getAttributeValue(i)); } catch (NumberFormatException e) { return def; } }
        return def;
    }
    public int getAttributeUnsignedIntValue(int i, int def) { return getAttributeIntValue(i, def); }
    public float getAttributeFloatValue(int i, float def) {
        int t = typeAt(i);
        if (t == 4) return Float.intBitsToFloat(dataAt(i));
        if (t >= 0x10 && t <= 0x1f) return dataAt(i);
        return def;
    }
    public String getIdAttribute() { return getAttributeValue(null, "id"); }
    public String getClassAttribute() { return getAttributeValue(null, "class"); }
    public int getIdAttributeResourceValue(int def) { return getAttributeResourceValue(null, "id", def); }
    public int getStyleAttribute() {
        int n = getAttributeCount();
        for (int i = 0; i < n; i++) if (an[base() + i].equals("style") && ans[base() + i].isEmpty()) return at[base() + i] == 1 ? ad[base() + i] : 0;
        return 0;
    }
}
