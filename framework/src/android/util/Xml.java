package android.util;

import org.xmlpull.v1.XmlPullParser;
import org.xmlpull.v1.XmlPullParserException;
import org.xmlpull.v1.XmlSerializer;

/** DexVM: 文字の XML は libcore の kxml で読み書きする */
public class Xml {
    public static String FEATURE_RELAXED = "http://xmlpull.org/v1/doc/features.html#relaxed";

    public static AttributeSet asAttributeSet(XmlPullParser p) {
        if (p instanceof AttributeSet) return (AttributeSet) p;
        throw new UnsupportedOperationException("asAttributeSet: " + p);
    }

    public static XmlPullParser newPullParser() {
        try {
            XmlPullParser p = (XmlPullParser) Class.forName("com.android.org.kxml2.io.KXmlParser").getDeclaredConstructor().newInstance();
            p.setFeature(XmlPullParser.FEATURE_PROCESS_DOCDECL, true);
            p.setFeature(XmlPullParser.FEATURE_PROCESS_NAMESPACES, true);
            return p;
        } catch (Exception e) { throw new AssertionError(e); }
    }

    public static XmlSerializer newSerializer() {
        try {
            return (XmlSerializer) Class.forName("com.android.org.kxml2.io.KXmlSerializer").getDeclaredConstructor().newInstance();
        } catch (Exception e) { throw new AssertionError(e); }
    }

    public static void parse(String xml, org.xml.sax.ContentHandler h) throws org.xml.sax.SAXException {
        throw new UnsupportedOperationException("Xml.parse");
    }
}
