package dexvm.sys;

import android.hardware.input.IInputDevicesChangedListener;
import android.hardware.input.IInputManager;
import android.view.InputDevice;
import android.view.KeyCharacterMap;
import android.view.MotionEvent;

/**
 * 本物の InputManagerService の代わり。入力の機器は 2 つ:
 *  -1 = 仮想のキーボード（本物の Android にもいつもある。文字の表は /system/usr/keychars/Virtual.kcm）
 *   1 = タッチの画面（ページの指・マウスはここから来る）
 */
public abstract class InputManagerService extends InputManagerServiceDefaults {
    // 入力機器の電池: DexVM の機器（画面・キーボード）に電池は無い。本物の BatteryController と同じく「無い」の状態を返す
    // （null を返すと InputDevice.getBatteryState() の中で落ちる）
    @Override public android.hardware.input.IInputDeviceBatteryState getBatteryState(int deviceId) {
        android.hardware.input.IInputDeviceBatteryState s = new android.hardware.input.IInputDeviceBatteryState();
        s.deviceId = deviceId; s.isPresent = false; s.status = android.os.BatteryManager.BATTERY_STATUS_UNKNOWN; s.capacity = Float.NaN;
        s.updateTime = android.os.SystemClock.uptimeMillis();
        return s;
    }
    private InputDevice virtualKeyboard, touchScreen;

    private InputDevice keyboard() {
        if (virtualKeyboard == null) {
            KeyCharacterMap kcm = Sys.loadKeyCharacterMap("/system/usr/keychars/Virtual.kcm");
            virtualKeyboard = new InputDevice.Builder()
                .setId(KeyCharacterMap.VIRTUAL_KEYBOARD).setGeneration(1).setName("Virtual")
                .setDescriptor("a718a782d34bc767f4689c232d64d527998ea7fd")
                .setSources(InputDevice.SOURCE_KEYBOARD).setKeyboardType(InputDevice.KEYBOARD_TYPE_ALPHABETIC)
                .setKeyCharacterMap(kcm).setEnabled(true).build();
        }
        return virtualKeyboard;
    }
    private InputDevice touch() {
        if (touchScreen == null) {
            android.view.DisplayInfo di = DisplayManagerService.info();
            int[] wh = { di.logicalWidth, di.logicalHeight };
            touchScreen = new InputDevice.Builder()
                .setId(1).setGeneration(1).setName("dexvm_touchscreen")
                .setDescriptor("dexvm-touchscreen-0").setSources(InputDevice.SOURCE_TOUCHSCREEN)
                .setKeyboardType(InputDevice.KEYBOARD_TYPE_NONE)
                .setKeyCharacterMap(Sys.loadKeyCharacterMap("/system/usr/keychars/Generic.kcm"))
                .setEnabled(true)
                .addMotionRange(MotionEvent.AXIS_X, InputDevice.SOURCE_TOUCHSCREEN, 0, wh[0] - 1, 0, 0, 0)
                .addMotionRange(MotionEvent.AXIS_Y, InputDevice.SOURCE_TOUCHSCREEN, 0, wh[1] - 1, 0, 0, 0)
                .addMotionRange(MotionEvent.AXIS_PRESSURE, InputDevice.SOURCE_TOUCHSCREEN, 0, 1, 0, 0, 0)
                .addMotionRange(MotionEvent.AXIS_SIZE, InputDevice.SOURCE_TOUCHSCREEN, 0, 1, 0, 0, 0)
                .build();
        }
        return touchScreen;
    }

    @Override public InputDevice getInputDevice(int id) {
        if (id == KeyCharacterMap.VIRTUAL_KEYBOARD) return keyboard();
        if (id == 1) return touch();
        return null;
    }
    @Override public int[] getInputDeviceIds() { return new int[] { KeyCharacterMap.VIRTUAL_KEYBOARD, 1 }; }
    @Override public boolean hasKeys(int deviceId, int sourceMask, int[] keyCodes, boolean[] keyExists) {
        // 仮想のキーボードは全部のキーを持つ
        boolean any = false;
        for (int i = 0; i < keyCodes.length && i < keyExists.length; i++) {
            boolean has = deviceId == -1 || deviceId == KeyCharacterMap.VIRTUAL_KEYBOARD;
            if ((sourceMask & InputDevice.SOURCE_KEYBOARD) == InputDevice.SOURCE_KEYBOARD) has = true;
            keyExists[i] = has; any |= has;
        }
        return any;
    }
    @Override public void registerInputDevicesChangedListener(IInputDevicesChangedListener l) { }
    @Override public int getKeyCodeForKeyLocation(int deviceId, int locationKeyCode) { return locationKeyCode; }
    @Override public int getMousePointerSpeed() { return 0; }
    @Override public String getVelocityTrackerStrategy() { return "default"; }
    @Override public int isInTabletMode() { return 0; }    // SWITCH_STATE_OFF

    // --- step53: 入力に本物の署名は付けていないので「確かめられない」（null）。本物でも作り物の入力には null を返す
    @Override public android.view.VerifiedInputEvent verifyInputEvent(android.view.InputEvent e) { return null; }
    // --- step56k: タッチの補正は無し（そのまま）
    @Override public android.hardware.input.TouchCalibration getTouchCalibrationForInputDevice(String descriptor, int rotation) { return android.hardware.input.TouchCalibration.IDENTITY; }
}
