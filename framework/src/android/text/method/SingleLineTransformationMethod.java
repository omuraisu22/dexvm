package android.text.method;
public class SingleLineTransformationMethod extends ReplacementTransformationMethod {
    private static SingleLineTransformationMethod inst;
    public static SingleLineTransformationMethod getInstance() { if (inst == null) inst = new SingleLineTransformationMethod(); return inst; }
    protected char[] getOriginal() { return new char[] { '\n', '\r' }; }
    protected char[] getReplacement() { return new char[] { ' ', '﻿' }; }
}
