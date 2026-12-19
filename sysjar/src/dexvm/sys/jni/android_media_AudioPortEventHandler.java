package dexvm.sys.jni;

/** android.media.AudioPortEventHandler の native（AudioPortEventHandler は public でないので this は Object で受ける）。音の出口は変わらないので知らせることは無い */
public final class android_media_AudioPortEventHandler {
    public static void native_setup(Object h, Object ref) {}
    public static void native_finalize(Object h) {}
}
