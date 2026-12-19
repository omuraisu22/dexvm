package dexvm.sys;

import android.os.Handler;
import android.os.Looper;
import android.view.InputEventReceiver;

/** 入力の的が変わったことを窓に知らせる（本物は InputDispatcher が FocusEvent を InputChannel に送り、受け手の Looper で onFocusEvent が呼ばれる） */
public final class Focus {
    public static void post(Object receiver, boolean hasFocus) {
        final InputEventReceiver r = (InputEventReceiver) receiver;
        new Handler(Looper.getMainLooper()).post(() -> r.onFocusEvent(hasFocus));
    }
}
