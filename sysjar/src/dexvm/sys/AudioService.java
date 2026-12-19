package dexvm.sys;

import android.media.AudioManager;
import android.media.IAudioService;

/** 本物の AudioService の代わり。音量は固定（音楽 15 段の 10 など）。効果音（押した音）は今は鳴らさない */
public abstract class AudioService extends AudioServiceDefaults {
    // 音を出す物（AudioTrack・MediaPlayer）の届け出。本物は一覧を作って「いま音を出しているアプリ」を知らせるだけなので、番号を返して覚えない
    private static int nextPiid = 100;
    @Override public synchronized int trackPlayer(android.media.PlayerBase.PlayerIdCard pic) { return nextPiid++; }
    @Override public void playerAttributes(int piid, android.media.AudioAttributes attr) {}
    @Override public void playerEvent(int piid, int event, int[] eventValues) {}
    @Override public void playerSessionId(int piid, int sessionId) {}
    @Override public void playerHasOpPlayAudio(int piid, boolean hasOpPlayAudio) {}
    @Override public void releasePlayer(int piid) {}
    @Override public synchronized int trackRecorder(android.os.IBinder recorder) { return nextPiid++; }
    @Override public void recorderEvent(int riid, int event) {}
    @Override public void releaseRecorder(int riid) {}
    @Override public void portEvent(int portId, int event, android.os.PersistableBundle extras) {}
    // 立体音響は無いので、知らせを頼まれても覚えるだけ（知らせることが起きない）
    @Override public void registerSpatializerCallback(android.media.ISpatializerCallback cb) {}
    @Override public void unregisterSpatializerCallback(android.media.ISpatializerCallback cb) {}
    @Override public void registerSpatializerOutputCallback(android.media.ISpatializerOutputCallback cb) {}
    @Override public void unregisterSpatializerOutputCallback(android.media.ISpatializerOutputCallback cb) {}

    private static final int[] MAX = { 5, 7, 7, 15, 7, 7, 15, 7, 15, 15, 15, 15 };
    @Override public void playSoundEffect(int effectType, int userId) {}   // 押した時の音は鳴らさない（本物も設定で切れる）
    @Override public void playSoundEffectVolume(int effectType, float volume) {}
    @Override public boolean areNavigationRepeatSoundEffectsEnabled() { return false; }
    @Override public boolean isHomeSoundEffectEnabled() { return false; }
    @Override public boolean loadSoundEffects() { return true; }
    @Override public int getStreamMaxVolume(int stream) { return stream >= 0 && stream < MAX.length ? MAX[stream] : 15; }
    // 音の順番（オーディオフォーカス）: ほかに音を出すアプリは無いので、いつも「もらえた」（AUDIOFOCUS_REQUEST_GRANTED = 1）
    @Override public int requestAudioFocus(android.media.AudioAttributes aa, int durationHint, android.os.IBinder cb, android.media.IAudioFocusDispatcher fd,
            String clientId, String callingPackageName, String attributionTag, int flags, android.media.audiopolicy.IAudioPolicyCallback pcb, int sdk, android.os.IBinder token) { return 1; }
    @Override public int abandonAudioFocus(android.media.IAudioFocusDispatcher fd, String clientId, android.media.AudioAttributes aa, String callingPackageName, android.os.IBinder token) { return 1; }
    @Override public int getSpatializerImmersiveAudioLevel() { return 0; }   // SPATIALIZER_IMMERSIVE_LEVEL_NONE
    @Override public boolean isSpatializerAvailable() { return false; }
    @Override public boolean isSpatializerEnabled() { return false; }
    // 一番小さい音量（通話だけ 1、ほかは 0。本物の Android と同じ）
    @Override public int getStreamMinVolume(int stream) { return stream == 0 ? 1 : 0; }

    // --- step50: よく聞かれる問いに本物らしく答える ---
    private static final int[] ALIAS = { 0, 2, 2, 3, 4, 2, 0, 2, 2, 3, 3, 3 };   // 電話の端末と同じ（通知・システムは着信音に連動）
    @Override public boolean isAudioServerRunning() { return true; }
    @Override public int getStreamTypeAlias(int stream) { return stream >= 0 && stream < ALIAS.length ? ALIAS[stream] : stream; }
    @Override public int getUiSoundsStreamType() { return AudioManager.STREAM_RING; }
    @Override public boolean isStreamAffectedByMute(int stream) { return true; }
    @Override public boolean isStreamAffectedByRingerMode(int stream) { return stream == 1 || stream == 2 || stream == 5 || stream == 7; }
    @Override public boolean isStreamMutableByUi(int stream) { return true; }
    @Override public boolean isValidRingerMode(int mode) { return mode >= 0 && mode <= 2; }
    @Override public boolean shouldVibrate(int vibrateType) { return false; }   // 振動の部品は無い
    @Override public boolean isMusicActive(boolean remotely) { return false; }
    @Override public boolean isBluetoothA2dpOn() { return false; }
    @Override public boolean isVolumeFixed() { return false; }
    @Override public boolean isCameraSoundForced() { return false; }
    @Override public int getDeviceMaskForStream(int stream) { return 2; }      // DEVICE_OUT_SPEAKER
    @Override public int getMinInputGainIndex() { return 0; }
    @Override public int getMaxInputGainIndex() { return 100; }
    @Override public int getInputGainIndex(android.media.AudioDeviceAttributes ada) { return 50; }
    @Override public boolean isInputGainFixed(android.media.AudioDeviceAttributes ada) { return true; }
    @Override public int getVolumeGroupMaxVolumeIndex(int groupId) { return 15; }
    @Override public int getVolumeGroupMinVolumeIndex(int groupId) { return 0; }
    @Override public int getVolumeGroupVolumeIndex(int groupId) { return 10; }
    @Override public int getLastAudibleVolumeForVolumeGroup(int groupId) { return 10; }
    @Override public boolean isVolumeGroupMuted(int groupId) { return false; }
    @Override public int getActualHeadTrackingMode() { return -2; }           // HEAD_TRACKING_MODE_UNSUPPORTED
    @Override public int getDesiredHeadTrackingMode() { return -2; }
    @Override public boolean shouldNotificationSoundPlay(android.media.AudioAttributes aa) { return true; }
    @Override public boolean isSurroundFormatEnabled(int audioFormat) { return false; }
    @Override public boolean setSurroundFormatEnabled(int audioFormat, boolean enabled) { return false; }
    @Override public boolean setEncodedSurroundMode(int mode) { return true; }
    @Override public boolean setAdditionalOutputDeviceDelay(android.media.AudioDeviceAttributes d, long delayMillis) { return false; }
    @Override public boolean setBluetoothAudioDeviceCategory(String address, int category) { return false; }
    @Override public boolean createFocusEnvironment(android.os.IBinder token) { return true; }
    @Override public boolean destroyFocusEnvironment(android.os.IBinder token) { return true; }
    @Override public boolean isScoManagedByAudio() { return false; }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getDevicesForAttributes(android.media.AudioAttributes aa) { return speaker(); }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getDevicesForAttributesUnprotected(android.media.AudioAttributes aa) { return speaker(); }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getDevicesForAttributesAndUid(android.media.AudioAttributes aa, int uid) { return speaker(); }
    private static java.util.List<android.media.AudioDeviceAttributes> speaker() {
        java.util.ArrayList<android.media.AudioDeviceAttributes> l = new java.util.ArrayList<>();
        l.add(new android.media.AudioDeviceAttributes(android.media.AudioDeviceAttributes.ROLE_OUTPUT, android.media.AudioDeviceInfo.TYPE_BUILTIN_SPEAKER, ""));
        return l;
    }

    // --- step53: 音量・モード・ミュートなどを覚える（アプリが変えた値を読み返せる。iPad の本当の音量は変えない） ---
    private final int[] vol = { 4, 5, 5, 10, 5, 5, 10, 5, 10, 10, 10, 10 };
    private final int[] lastAudible = vol.clone();
    private final boolean[] muted = new boolean[12];
    private int mode = AudioManager.MODE_NORMAL, ringer = AudioManager.RINGER_MODE_NORMAL, capturePolicy = android.media.AudioAttributes.ALLOW_CAPTURE_BY_ALL;
    private boolean micMute, masterMute, speakerOn = true, scoOn;
    private final int[] vibrate = { 2, 2 };
    private final java.util.ArrayList<android.media.IAudioModeDispatcher> modeCbs = new java.util.ArrayList<>();
    private final java.util.ArrayList<android.media.ICommunicationDeviceDispatcher> commCbs = new java.util.ArrayList<>();
    private int alias(int stream) { int a = getStreamTypeAlias(stream); return a >= 0 && a < vol.length ? a : 3; }
    @Override public synchronized int getStreamVolume(int stream) { int a = alias(stream); return muted[a] ? 0 : vol[a]; }
    @Override public synchronized int getLastAudibleStreamVolume(int stream) { return lastAudible[alias(stream)]; }
    @Override public synchronized boolean isStreamMute(int stream) { return muted[alias(stream)]; }
    @Override public synchronized boolean isMasterMute() { return masterMute; }
    @Override public synchronized int getMode() { return mode; }
    @Override public synchronized int getRingerModeExternal() { return ringer; }
    @Override public synchronized int getRingerModeInternal() { return ringer; }
    @Override public synchronized boolean isMicrophoneMuted() { return micMute; }
    @Override public synchronized boolean isSpeakerphoneOn() { return speakerOn; }
    @Override public synchronized boolean isBluetoothScoOn() { return scoOn; }
    @Override public synchronized int getVibrateSetting(int type) { return type >= 0 && type < 2 ? vibrate[type] : 0; }
    @Override public synchronized int getAllowedCapturePolicy() { return capturePolicy; }

    private void setVol(int stream, int index, int flags) {
        int a, old, now;
        synchronized (this) {
            a = alias(stream); old = getStreamVolume(stream);
            int max = getStreamMaxVolume(a), min = getStreamMinVolume(a);
            vol[a] = Math.max(min, Math.min(max, index));
            if (vol[a] > 0) { lastAudible[a] = vol[a]; muted[a] = false; }
            now = getStreamVolume(stream);
        }
        if (old != now) volumeChanged(stream, old, now);
    }
    // 本物と同じ知らせ（音量の表示を自分で持つアプリが受け取る）
    private static void volumeChanged(int stream, int old, int now) {
        try {
            android.content.Intent it = new android.content.Intent(AudioManager.ACTION_VOLUME_CHANGED);
            it.putExtra("android.media.EXTRA_VOLUME_STREAM_TYPE", stream);
            it.putExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", now);
            it.putExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", old);
            Components.broadcast(it, null, 0, null, null, false, false);
        } catch (Exception e) { android.util.Log.w("DexVM", "音量の知らせ: " + e); }
    }
    private void adjust(int stream, int direction, int flags) {
        int a;
        synchronized (this) { a = alias(stream); }
        switch (direction) {
            case AudioManager.ADJUST_RAISE: setVol(stream, vol[a] + 1, flags); break;
            case AudioManager.ADJUST_LOWER: setVol(stream, vol[a] - 1, flags); break;
            case AudioManager.ADJUST_MUTE: setMute(stream, true); break;
            case AudioManager.ADJUST_UNMUTE: setMute(stream, false); break;
            case AudioManager.ADJUST_TOGGLE_MUTE: setMute(stream, !isStreamMute(stream)); break;
            default: break;
        }
    }
    private void setMute(int stream, boolean m) {
        int old, now;
        synchronized (this) { old = getStreamVolume(stream); muted[alias(stream)] = m; now = getStreamVolume(stream); }
        if (old != now) volumeChanged(stream, old, now);
    }
    @Override public void setStreamVolume(int stream, int index, int flags, String pkg) { setVol(stream, index, flags); }
    @Override public void setStreamVolumeWithAttribution(int stream, int index, int flags, String pkg, String tag) { setVol(stream, index, flags); }
    @Override public void adjustStreamVolume(int stream, int dir, int flags, String pkg) { adjust(stream, dir, flags); }
    @Override public void adjustStreamVolumeWithAttribution(int stream, int dir, int flags, String pkg, String tag) { adjust(stream, dir, flags); }
    @Override public void adjustSuggestedStreamVolume(int dir, int stream, int flags) { adjust(stream == AudioManager.USE_DEFAULT_STREAM_TYPE ? AudioManager.STREAM_MUSIC : stream, dir, flags); }
    @Override public void adjustVolume(int dir, int flags) { adjust(AudioManager.STREAM_MUSIC, dir, flags); }
    @Override public void adjustVolumeGroupVolume(int group, int dir, int flags, String pkg) { adjust(AudioManager.STREAM_MUSIC, dir, flags); }
    @Override public void setVolumeGroupVolumeIndex(int group, int index, int flags, String pkg, String tag) { setVol(AudioManager.STREAM_MUSIC, index, flags); }
    @Override public synchronized void setMasterMute(boolean m, int flags, String pkg, int user, String tag) { masterMute = m; }
    @Override public synchronized void setMicrophoneMute(boolean m, String pkg, int user, String tag) { micMute = m; }
    @Override public void setRingerModeExternal(int m, String pkg) { setRinger(m); }
    @Override public void setRingerModeInternal(int m, String pkg) { setRinger(m); }
    private void setRinger(int m) {
        if (!isValidRingerMode(m)) return;
        synchronized (this) { if (ringer == m) return; ringer = m; }
        try {
            android.content.Intent it = new android.content.Intent(AudioManager.RINGER_MODE_CHANGED_ACTION);
            it.putExtra(AudioManager.EXTRA_RINGER_MODE, m);
            Components.broadcast(it, null, 0, null, null, false, false);
        } catch (Exception e) { android.util.Log.w("DexVM", "消音の知らせ: " + e); }
    }
    @Override public synchronized void setVibrateSetting(int type, int setting) { if (type >= 0 && type < 2) vibrate[type] = setting; }
    @Override public synchronized int setAllowedCapturePolicy(int p) { capturePolicy = p; return 0; }
    @Override public void setMode(int m, android.os.IBinder cb, String pkg) {
        java.util.ArrayList<android.media.IAudioModeDispatcher> cbs;
        synchronized (this) { if (mode == m || m < AudioManager.MODE_NORMAL) return; mode = m; cbs = new java.util.ArrayList<>(modeCbs); }
        for (android.media.IAudioModeDispatcher d : cbs) { try { d.dispatchAudioModeChanged(m); } catch (Exception e) { } }
    }
    @Override public synchronized void registerModeDispatcher(android.media.IAudioModeDispatcher d) { if (d != null) modeCbs.add(d); }
    @Override public synchronized void unregisterModeDispatcher(android.media.IAudioModeDispatcher d) { modeCbs.remove(d); }
    @Override public synchronized void registerCommunicationDeviceDispatcher(android.media.ICommunicationDeviceDispatcher d) { if (d != null) commCbs.add(d); }
    @Override public synchronized void unregisterCommunicationDeviceDispatcher(android.media.ICommunicationDeviceDispatcher d) { commCbs.remove(d); }
    @Override public synchronized void setSpeakerphoneOn(android.os.IBinder cb, boolean on, android.content.AttributionSource as) { speakerOn = on || true; }   // 出口はスピーカーだけ
    @Override public synchronized void setBluetoothScoOn(boolean on) { scoOn = false; }    // Bluetooth は無い
    @Override public void startBluetoothSco(android.os.IBinder cb, int type, android.content.AttributionSource as) {
        // Bluetooth の通話用の出口は無いので「つながらなかった」と知らせる（本物も無い時はこう返す）
        try {
            android.content.Intent it = new android.content.Intent(AudioManager.ACTION_SCO_AUDIO_STATE_UPDATED);
            it.putExtra(AudioManager.EXTRA_SCO_AUDIO_STATE, AudioManager.SCO_AUDIO_STATE_DISCONNECTED);
            it.putExtra(AudioManager.EXTRA_SCO_AUDIO_PREVIOUS_STATE, AudioManager.SCO_AUDIO_STATE_CONNECTING);
            Components.broadcast(it, null, 0, null, null, false, false);
        } catch (Exception e) { }
    }
    @Override public void stopBluetoothSco(android.os.IBinder cb, android.content.AttributionSource as) {}
    @Override public java.util.List<android.media.AudioDeviceAttributes> getAvailableCommunicationDevices() { return speaker(); }
    @Override public android.media.AudioDeviceAttributes getCommunicationDevice() { return speaker().get(0); }
    @Override public boolean setCommunicationDevice(android.os.IBinder cb, android.media.AudioDeviceAttributes d, android.content.AttributionSource as) {
        // 選べる出口はスピーカーだけ（null は「元に戻す」）
        return d == null || d.getType() == android.media.AudioDeviceInfo.TYPE_BUILTIN_SPEAKER;
    }
    @Override public int getEncodedSurroundMode(int targetSdk) { return AudioManager.ENCODED_SURROUND_OUTPUT_AUTO; }
    @Override public void unloadSoundEffects() {}
    @Override public void forceVolumeControlStream(int stream, android.os.IBinder cb) {}
    @Override public void registerPreferredMixerAttributesDispatcher(android.media.IPreferredMixerAttributesDispatcher d) {}
    // step56j: 音の混ぜ方（ビット完全など）の指定。DexVM の音の出口（ブラウザの音）は混ぜ方を選べないので、本物で
    // その混ぜ方が使えない時と同じ BAD_VALUE を返す（AudioManager は false を返す）。成功したふりはしない
    @Override public int setPreferredMixerAttributes(android.media.AudioAttributes a, int portId, android.media.AudioMixerAttributes m) {
        java.util.Objects.requireNonNull(a); java.util.Objects.requireNonNull(m);
        DefHit.once("AudioService.setPreferredMixerAttributes", "音の混ぜ方の指定は使えません（DexVM の音の出口では選べない）");
        return android.media.AudioSystem.BAD_VALUE;
    }
    @Override public void registerPlaybackCallback(android.media.IPlaybackConfigDispatcher d) {}
    @Override public void registerRecordingCallback(android.media.IRecordingConfigDispatcher d) {}

    // --- step53: 再生中・録音中の一覧（他のアプリの分を含む）は記録していないので空。本物でも、何も鳴っていなければ空
    @Override public java.util.List<android.media.AudioPlaybackConfiguration> getActivePlaybackConfigurations() { return new java.util.ArrayList<>(); }
    @Override public java.util.List<android.media.AudioRecordingConfiguration> getActiveRecordingConfigurations() { return new java.util.ArrayList<>(); }
    @Override public java.util.List<android.media.audiopolicy.AudioProductStrategy> getAudioProductStrategies(boolean all) { return new java.util.ArrayList<>(); }
    // 電話は無いので、通話を選り分ける音のモードも無い
    @Override public boolean isCallScreeningModeSupported() { return false; }
    // --- step56k
    // 好みのミキサーの設定を消す: 本物は MODIFY_AUDIO_SETTINGS が無ければ PERMISSION_DENIED を返す（例外ではない）
    @Override public int clearPreferredMixerAttributes(android.media.AudioAttributes attr, int portId) {
        if (!DefHit.holds("android.permission.MODIFY_AUDIO_SETTINGS")) return android.media.AudioSystem.PERMISSION_DENIED;
        return android.media.AudioSystem.SUCCESS;
    }
    // 音の出口の見張り: 出口はスピーカーだけで変わらないので、今の様子だけ返す
    @Override public android.media.AudioRoutesInfo startWatchingRoutes(android.media.IAudioRoutesObserver o) { return new android.media.AudioRoutesInfo(); }
}
