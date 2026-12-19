package com.android.icu.charset;

import java.nio.charset.Charset;

/** Charset.forName の中身（本物は ICU = C のライブラリ）。DexVM は Java で書いた文字コードを返す */
public final class CharsetFactory {
    private CharsetFactory() {}
    public static Charset create(String name) { return dexvm.cs.SimpleCharset.forName(name); }
    public static String[] getAvailableCharsetNames() { return dexvm.cs.SimpleCharset.NAMES.clone(); }
}
