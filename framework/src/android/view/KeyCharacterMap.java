package android.view;
public class KeyCharacterMap {
    public static final int VIRTUAL_KEYBOARD = -1, BUILT_IN_KEYBOARD = 0, NUMERIC = 1, PREDICTIVE = 2, ALPHA = 3, FULL = 4, SPECIAL_FUNCTION = 5;
    public static KeyCharacterMap load(int id) { return new KeyCharacterMap(); }
    public int getKeyboardType() { return FULL; }
    public int get(int code, int meta) { return new KeyEvent(0, code).getUnicodeChar(meta); }
    public KeyEvent[] getEvents(char[] c) { return null; }
    public boolean isPrintingKey(int code) { return get(code, 0) != 0; }
    public static boolean deviceHasKey(int k) { return false; }
    public static class KeyData { public char displayLabel, number; public char[] meta = new char[4]; }
}
