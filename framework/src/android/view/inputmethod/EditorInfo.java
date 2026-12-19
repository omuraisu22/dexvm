package android.view.inputmethod;

import android.os.Bundle;

/** 入力欄の情報（本物と同じ定数と欄） */
public class EditorInfo {
    private static final int TYPE_NULL = 0;
    public static final int IME_MASK_ACTION = 0xff, IME_ACTION_UNSPECIFIED = 0, IME_ACTION_NONE = 1, IME_ACTION_GO = 2,
        IME_ACTION_SEARCH = 3, IME_ACTION_SEND = 4, IME_ACTION_NEXT = 5, IME_ACTION_DONE = 6, IME_ACTION_PREVIOUS = 7;
    public static final int IME_FLAG_NO_PERSONALIZED_LEARNING = 0x1000000, IME_FLAG_NO_FULLSCREEN = 0x2000000,
        IME_FLAG_NAVIGATE_PREVIOUS = 0x4000000, IME_FLAG_NAVIGATE_NEXT = 0x8000000, IME_FLAG_NO_EXTRACT_UI = 0x10000000,
        IME_FLAG_NO_ACCESSORY_ACTION = 0x20000000, IME_FLAG_NO_ENTER_ACTION = 0x40000000, IME_FLAG_FORCE_ASCII = 0x80000000;
    public static final int IME_NULL = 0;
    public int inputType = TYPE_NULL;
    public int imeOptions = IME_NULL;
    public String privateImeOptions;
    public CharSequence actionLabel;
    public int actionId;
    public int initialSelStart = -1, initialSelEnd = -1, initialCapsMode;
    public CharSequence hintText;
    public CharSequence label;
    public String packageName;
    public int fieldId;
    public String fieldName;
    public Bundle extras;
    public String[] contentMimeTypes;
    public EditorInfo() {}
    public final void makeCompatible(int targetSdkVersion) {}
    public void setInitialSurroundingText(CharSequence t) {}
}
