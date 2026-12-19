package android.view;
public final class InputDevice {
    public static final int SOURCE_CLASS_POINTER = 2, SOURCE_TOUCHSCREEN = 0x1002, SOURCE_MOUSE = 0x2002, SOURCE_KEYBOARD = 0x101, SOURCE_DPAD = 0x201,
        SOURCE_GAMEPAD = 0x401, SOURCE_JOYSTICK = 0x01000010, SOURCE_ROTARY_ENCODER = 0x400000, SOURCE_STYLUS = 0x4002, SOURCE_UNKNOWN = 0, SOURCE_ANY = -256;
    public static InputDevice getDevice(int id) { return null; }
    public static int[] getDeviceIds() { return new int[0]; }
    public static final class MotionRange { public float getMin() { return 0; } public float getMax() { return 0; } public float getRange() { return 0; } public int getSource() { return 0; } public int getAxis() { return 0; } }
}
