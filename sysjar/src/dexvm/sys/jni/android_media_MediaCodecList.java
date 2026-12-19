package dexvm.sys.jni;

import android.media.DexvmMedia;
import android.media.MediaCodecInfo;
import java.util.Map;

/** android.media.MediaCodecList の native。ページが変換できる形式だけを並べる */
public final class android_media_MediaCodecList {
    public static void native_init() {}
    public static int native_getCodecCount() { return DexvmMedia.codecCount(); }
    public static String getCodecName(int i) { return DexvmMedia.codecName(i); }
    public static String getCanonicalName(int i) { return DexvmMedia.codecName(i); }
    public static int getAttributes(int i) { return DexvmMedia.attributes(i); }
    public static int getSecurityModel(int i) { return 0; }   // SECURITY_MODEL_SANDBOXED
    public static String[] getSupportedTypes(int i) { return DexvmMedia.supportedTypes(i); }
    public static MediaCodecInfo.CodecCapabilities getCodecCapabilities(int i, String type) { return DexvmMedia.capabilities(i, type); }
    public static int findCodecByName(String name) { return DexvmMedia.findByName(name); }
    public static Map<String, Object> native_getGlobalSettings() { return DexvmMedia.globalSettings(); }
}
