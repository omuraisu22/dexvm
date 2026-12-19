package android.text.method;
public class HideReturnsTransformationMethod extends ReplacementTransformationMethod {
    private static HideReturnsTransformationMethod inst;
    public static HideReturnsTransformationMethod getInstance() { if (inst == null) inst = new HideReturnsTransformationMethod(); return inst; }
    protected char[] getOriginal() { return new char[] { '\r' }; }
    protected char[] getReplacement() { return new char[] { '﻿' }; }
}
