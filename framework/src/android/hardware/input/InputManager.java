package android.hardware.input;

import android.os.Handler;
import android.view.InputDevice;

/** 入力の機械（キーボード・ゲームパッドなど）の一覧。DexVM の iPad は画面のタッチだけ */
public final class InputManager {
    public interface InputDeviceListener {
        void onInputDeviceAdded(int id);
        void onInputDeviceRemoved(int id);
        void onInputDeviceChanged(int id);
    }
    public InputManager() {}
    public int[] getInputDeviceIds() { return new int[0]; }
    public InputDevice getInputDevice(int id) { return null; }
    public void registerInputDeviceListener(InputDeviceListener l, Handler h) {}
    public void unregisterInputDeviceListener(InputDeviceListener l) {}
    public float getMaximumObscuringOpacityForTouch() { return 0.8f; }
    public boolean isStylusPointerIconEnabled() { return false; }
}
