package dexvm.sys.jni;

/** android.media.audiopolicy.AudioVolumeGroup の native。音量の組み分けは持たないので空（音量は昔の stream ごとに AudioService が持つ） */
public final class android_media_audiopolicy_AudioVolumeGroup {
    public static int native_list_audio_volume_groups(java.util.ArrayList<?> out) { return 0; }
}
