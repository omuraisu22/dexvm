package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（AudioService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class AudioServiceDefaults extends android.media.IAudioService.Stub {
    protected AudioServiceDefaults() { super(); }
    protected AudioServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public int abandonAudioFocusForTest(android.media.IAudioFocusDispatcher p0, java.lang.String p1, android.media.AudioAttributes p2, java.lang.String p3, android.os.IBinder p4) { throw DefHit.deny("AudioService.abandonAudioFocusForTest", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public void addAssistantServicesUids(int[] p0) { throw DefHit.deny("AudioService.addAssistantServicesUids", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void addLoudnessCodecInfo(int p0, int p1, android.media.LoudnessCodecInfo p2) { /* 本物と同じ答え */ }
    @Override public int addMixForPolicy(android.media.audiopolicy.AudioPolicyConfig p0, android.media.audiopolicy.IAudioPolicyCallback p1) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public void addOnDevicesForAttributesChangedListener(android.media.AudioAttributes p0, android.media.IDevicesForAttributesCallback p1) { throw DefHit.deny("AudioService.addOnDevicesForAttributesChangedListener", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void addSpatializerCompatibleAudioDevice(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.addSpatializerCompatibleAudioDevice", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void adjustStreamVolumeForUid(int p0, int p1, int p2, java.lang.String p3, int p4, int p5, android.os.UserHandle p6, int p7) { throw DefHit.denyMsg("AudioService.adjustStreamVolumeForUid", "Should only be called from system process"); }
    @Override public void adjustSuggestedStreamVolumeForUid(int p0, int p1, int p2, java.lang.String p3, int p4, int p5, android.os.UserHandle p6, int p7) { throw DefHit.denyMsg("AudioService.adjustSuggestedStreamVolumeForUid", "Should only be called from system process"); }
    @Override public void adjustVolumeForDevice(android.media.VolumeInfo p0, int p1, android.media.AudioDeviceAttributes p2, java.lang.String p3) { throw DefHit.deny("AudioService.adjustVolumeForDevice", "android.permission.MANAGE_ASSISTANT_AUDIO"); }
    @Override public boolean canBeSpatialized(android.media.AudioAttributes p0, android.media.AudioFormat p1) { /* 本物と同じ答え */ return false; }
    @Override public void cancelMuteAwaitConnection(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.cancelMuteAwaitConnection", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int clearFadeManagerConfigurationForFocusLoss() { throw DefHit.deny("AudioService.clearFadeManagerConfigurationForFocusLoss", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int clearPreferredDevicesForCapturePreset(int p0) { throw DefHit.deny("AudioService.clearPreferredDevicesForCapturePreset", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public android.media.audio.IAudioModeSession createAudioModeSession(android.media.audio.AudioModeSessionRequest p0, android.media.audio.IAudioModeSessionCallback p1) { throw DefHit.deny("AudioService.createAudioModeSession", "android.permission.MODIFY_PHONE_STATE"); }
    @Override public void disableSafeMediaVolume(java.lang.String p0) { throw DefHit.deny("AudioService.disableSafeMediaVolume", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public int dispatchFocusChange(android.media.AudioFocusInfo p0, int p1, android.media.audiopolicy.IAudioPolicyCallback p2) { /* 本物と同じ答え */ return (int) 0; }
    @Override public int dispatchFocusChangeWithFade(android.media.AudioFocusInfo p0, int p1, android.media.audiopolicy.IAudioPolicyCallback p2, java.util.List<android.media.AudioFocusInfo> p3, android.media.FadeManagerConfiguration p4) { throw DefHit.deny("AudioService.dispatchFocusChangeWithFade", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean enterAudioFocusFreezeForTest(android.os.IBinder p0, int[] p1) { throw DefHit.deny("AudioService.enterAudioFocusFreezeForTest", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean enterFocusIsolation(int p0, android.os.IBinder p1) { throw DefHit.deny("AudioService.enterFocusIsolation", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean exitAudioFocusFreezeForTest(android.os.IBinder p0) { throw DefHit.deny("AudioService.exitAudioFocusFreezeForTest", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean exitFocusIsolation(android.os.IBinder p0, int p1) { throw DefHit.deny("AudioService.exitFocusIsolation", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void forceComputeCsdOnAllDevices(boolean p0) { throw DefHit.deny("AudioService.forceComputeCsdOnAllDevices", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void forceRemoteSubmixFullVolume(boolean p0, android.os.IBinder p1) { /* 本物と同じ答え */ }
    @Override public void forceUseFrameworkMel(boolean p0) { throw DefHit.deny("AudioService.forceUseFrameworkMel", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int[] getActiveAssistantServiceUids() { throw DefHit.deny("AudioService.getActiveAssistantServiceUids", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public long getAdditionalOutputDeviceDelay(android.media.AudioDeviceAttributes p0) { /* 本物と同じ答え */ return (long) 0; }
    @Override public int[] getAssistantServicesUids() { throw DefHit.deny("AudioService.getAssistantServicesUids", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public java.util.List<android.media.audiopolicy.AudioVolumeGroup> getAudioVolumeGroups() { throw DefHit.deny("AudioService.getAudioVolumeGroups", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int getBluetoothAudioDeviceCategory(java.lang.String p0) { throw DefHit.deny("AudioService.getBluetoothAudioDeviceCategory", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public float getCsd() { throw DefHit.deny("AudioService.getCsd", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int getCurrentAudioFocus(android.os.IBinder p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public android.media.VolumeInfo getDefaultVolumeInfo() { throw DefHit.deny("AudioService.getDefaultVolumeInfo", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public android.media.VolumeInfo getDeviceVolume(android.media.VolumeInfo p0, android.media.AudioDeviceAttributes p1, java.lang.String p2) { throw DefHit.deny("AudioService.getDeviceVolume", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int getDeviceVolumeBehavior(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.getDeviceVolumeBehavior", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int getDirectPlaybackSupport(android.media.AudioFormat p0, android.media.AudioAttributes p1) { /* 本物と同じ答え */ return (int) 0; }
    @Override public android.media.FadeManagerConfiguration getFadeManagerConfigurationForFocusLoss() { throw DefHit.deny("AudioService.getFadeManagerConfigurationForFocusLoss", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public long getFadeOutDurationOnFocusLossMillis(android.media.AudioAttributes p0) { throw DefHit.deny("AudioService.getFadeOutDurationOnFocusLossMillis", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public java.util.List getFocusDuckedUidsForTest() { throw DefHit.deny("AudioService.getFocusDuckedUidsForTest", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public long getFocusFadeOutDurationForTest() { throw DefHit.deny("AudioService.getFocusFadeOutDurationForTest", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public int getFocusRampTimeMs(int p0, android.media.AudioAttributes p1) { /* 本物と同じ答え */ return (int) 0; }
    @Override public java.util.List<android.media.AudioFocusInfo> getFocusStack() { throw DefHit.deny("AudioService.getFocusStack", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public long getFocusUnmuteDelayAfterFadeOutForTest() { throw DefHit.deny("AudioService.getFocusUnmuteDelayAfterFadeOutForTest", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public android.media.AudioHalVersionInfo getHalVersion() { /* 本物と同じ答え */ return null; }
    @Override public java.util.List getIndependentStreamTypes() { throw DefHit.deny("AudioService.getIndependentStreamTypes", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public android.os.PersistableBundle getLoudnessParams(android.media.LoudnessCodecInfo p0) { /* 本物と同じ答え */ return null; }
    @Override public long getMaxAdditionalOutputDeviceDelay(android.media.AudioDeviceAttributes p0) { /* 本物と同じ答え */ return (long) 0; }
    @Override public android.media.AudioDeviceAttributes getMutingExpectedDevice() { throw DefHit.deny("AudioService.getMutingExpectedDevice", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public android.media.IAudioManagerNative getNativeInterface() { /* 本物と同じ答え */ return null; }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getNonDefaultDevicesForStrategy(int p0) { throw DefHit.deny("AudioService.getNonDefaultDevicesForStrategy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public float getOutputRs2UpperBound() { throw DefHit.deny("AudioService.getOutputRs2UpperBound", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getPreferredDevicesForCapturePreset(int p0) { throw DefHit.deny("AudioService.getPreferredDevicesForCapturePreset", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getPreferredDevicesForStrategy(int p0) { throw DefHit.deny("AudioService.getPreferredDevicesForStrategy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public android.media.AudioMixerAttributes getPreferredMixerAttributes(android.media.AudioAttributes p0, int p1) { /* 本物と同じ答え */ return null; }
    @Override public java.util.List<android.media.audiopolicy.AudioMix> getRegisteredPolicyMixes() { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public java.util.List getReportedSurroundFormats() { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public android.media.IRingtonePlayer getRingtonePlayer() { /* 本物と同じ答え */ return null; }
    @Override public java.util.List getSpatializedChannelMasks() { /* 本物と同じ答え */ return new java.util.ArrayList<>(); }
    @Override public java.util.List<android.media.AudioDeviceAttributes> getSpatializerCompatibleAudioDevices() { throw DefHit.deny("AudioService.getSpatializerCompatibleAudioDevices", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public int getSpatializerOutput() { throw DefHit.deny("AudioService.getSpatializerOutput", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void getSpatializerParameter(int p0, byte[] p1) { throw DefHit.deny("AudioService.getSpatializerParameter", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public int[] getSupportedHeadTrackingModes() { throw DefHit.deny("AudioService.getSupportedHeadTrackingModes", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public int[] getSupportedSystemUsages() { throw DefHit.deny("AudioService.getSupportedSystemUsages", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public java.util.Map getSurroundFormats() { /* 本物と同じ答え */ return new java.util.HashMap<>(); }
    @Override public android.os.UserHandle getUserHandleForZoneId(int p0) { throw DefHit.deny("AudioService.getUserHandleForZoneId", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public android.media.IVolumeController getVolumeController() { throw DefHit.deny("AudioService.getVolumeController", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public int getVolumeGroupIdForAttributes(android.media.AudioAttributes p0, int p1) { throw DefHit.deny("AudioService.getVolumeGroupIdForAttributes", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public android.media.VolumePolicy getVolumePolicy() { /* 本物と同じ答え */ return null; }
    @Override public int getZoneIdForAudioVolumeGroupId(int p0) { throw DefHit.deny("AudioService.getZoneIdForAudioVolumeGroupId", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void handleBluetoothActiveDeviceChanged(android.bluetooth.BluetoothDevice p0, android.bluetooth.BluetoothDevice p1, android.media.BluetoothProfileConnectionInfo p2) { throw DefHit.deny("AudioService.handleBluetoothActiveDeviceChanged", "android.permission.BLUETOOTH_STACK"); }
    @Override public void handleBluetoothHfpAudioDisconnected(android.bluetooth.BluetoothDevice p0, int p1) { throw DefHit.deny("AudioService.handleBluetoothHfpAudioDisconnected", "android.permission.BLUETOOTH_STACK"); }
    @Override public void handleVolumeKey(android.view.KeyEvent p0, boolean p1, java.lang.String p2, java.lang.String p3) { /* 本物と同じ答え */ }
    @Override public boolean hasAudioFocus(java.lang.String p0) { throw DefHit.deny("AudioService.hasAudioFocus", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public boolean hasHapticChannels(android.net.Uri p0) { /* 本物と同じ答え */ return false; }
    @Override public boolean hasHeadTracker(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.hasHeadTracker", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public boolean hasRegisteredDynamicPolicy() { /* 本物と同じ答え */ return false; }
    @Override public boolean isBluetoothAudioDeviceCategoryFixed(java.lang.String p0) { throw DefHit.deny("AudioService.isBluetoothAudioDeviceCategoryFixed", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean isBluetoothVariableLatencyEnabled() { throw DefHit.deny("AudioService.isBluetoothVariableLatencyEnabled", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public boolean isCsdAsAFeatureAvailable() { throw DefHit.deny("AudioService.isCsdAsAFeatureAvailable", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean isCsdAsAFeatureEnabled() { throw DefHit.deny("AudioService.isCsdAsAFeatureEnabled", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean isCsdEnabled() { throw DefHit.deny("AudioService.isCsdEnabled", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public boolean isHdmiSystemAudioSupported() { /* 本物と同じ答え */ return false; }
    @Override public boolean isHeadTrackerAvailable() { /* 本物と同じ答え */ return false; }
    @Override public boolean isHeadTrackerEnabled(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.isHeadTrackerEnabled", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public boolean isHotwordStreamSupported(boolean p0) { throw DefHit.deny("AudioService.isHotwordStreamSupported", "android.permission.CAPTURE_AUDIO_HOTWORD"); }
    @Override public boolean isMultiAudioFocusEnabled() { /* 本物と同じ答え */ return false; }
    @Override public boolean isPstnCallAudioInterceptable() { throw DefHit.deny("AudioService.isPstnCallAudioInterceptable", "android.permission.CALL_AUDIO_INTERCEPTION"); }
    @Override public boolean isSpatializerAvailableForDevice(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.isSpatializerAvailableForDevice", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public boolean isUltrasoundSupported() { throw DefHit.deny("AudioService.isUltrasoundSupported", "android.permission.ACCESS_ULTRASOUND"); }
    @Override public boolean isVolumeControlUsingVolumeGroups() { throw DefHit.deny("AudioService.isVolumeControlUsingVolumeGroups", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void lowerVolumeToRs1(java.lang.String p0) { throw DefHit.deny("AudioService.lowerVolumeToRs1", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void muteAwaitConnection(int[] p0, android.media.AudioDeviceAttributes p1, long p2) { throw DefHit.deny("AudioService.muteAwaitConnection", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void notifyAbsoluteVolumeChanged(android.media.VolumeInfo p0, android.media.AudioDeviceAttributes p1, java.lang.String p2) { throw DefHit.deny("AudioService.notifyAbsoluteVolumeChanged", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void notifyVolumeControllerVisible(android.media.IVolumeController p0, boolean p1) { throw DefHit.deny("AudioService.notifyVolumeControllerVisible", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void permissionUpdateBarrier(boolean p0) { /* 本物と同じ答え */ }
    @Override public void recenterHeadTracker() { throw DefHit.deny("AudioService.recenterHeadTracker", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public java.lang.String registerAudioPolicy(android.media.audiopolicy.AudioPolicyConfig p0, android.media.audiopolicy.IAudioPolicyCallback p1, boolean p2, boolean p3, boolean p4, boolean p5, android.media.projection.IMediaProjection p6, android.content.AttributionSource p7) { /* 本物と同じ答え */ return null; }
    @Override public void registerAudioServerStateDispatcher(android.media.IAudioServerStateDispatcher p0) { throw DefHit.deny("AudioService.registerAudioServerStateDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void registerAudioVolumeCallback(android.media.audiopolicy.IAudioVolumeChangeDispatcher p0) { throw DefHit.deny("AudioService.registerAudioVolumeCallback", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void registerCapturePresetDevicesRoleDispatcher(android.media.ICapturePresetDevicesRoleDispatcher p0) { throw DefHit.deny("AudioService.registerCapturePresetDevicesRoleDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void registerDeviceVolumeBehaviorDispatcher(boolean p0, android.media.IDeviceVolumeBehaviorDispatcher p1) { throw DefHit.deny("AudioService.registerDeviceVolumeBehaviorDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void registerDeviceVolumeDispatcherForAbsoluteVolume(boolean p0, android.media.IAudioDeviceVolumeDispatcher p1, java.lang.String p2, android.media.AudioDeviceAttributes p3, java.util.List<android.media.VolumeInfo> p4, boolean p5, int p6) { throw DefHit.deny("AudioService.registerDeviceVolumeDispatcherForAbsoluteVolume", "android.permission.BLUETOOTH_PRIVILEGED"); }
    @Override public void registerHeadToSoundstagePoseCallback(android.media.ISpatializerHeadToSoundStagePoseCallback p0) { throw DefHit.deny("AudioService.registerHeadToSoundstagePoseCallback", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void registerLoudnessCodecUpdatesDispatcher(android.media.ILoudnessCodecUpdatesDispatcher p0) { /* 本物と同じ答え */ }
    @Override public void registerMuteAwaitConnectionDispatcher(android.media.IMuteAwaitConnectionCallback p0, boolean p1) { throw DefHit.deny("AudioService.registerMuteAwaitConnectionDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void registerSpatializerHeadTrackerAvailableCallback(android.media.ISpatializerHeadTrackerAvailableCallback p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void registerSpatializerHeadTrackingCallback(android.media.ISpatializerHeadTrackingModeCallback p0) { throw DefHit.deny("AudioService.registerSpatializerHeadTrackingCallback", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void registerStrategyNonDefaultDevicesDispatcher(android.media.IStrategyNonDefaultDevicesDispatcher p0) { throw DefHit.deny("AudioService.registerStrategyNonDefaultDevicesDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void registerStrategyPreferredDevicesDispatcher(android.media.IStrategyPreferredDevicesDispatcher p0) { throw DefHit.deny("AudioService.registerStrategyPreferredDevicesDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void registerStreamAliasingDispatcher(android.media.IStreamAliasingDispatcher p0, boolean p1) { throw DefHit.deny("AudioService.registerStreamAliasingDispatcher", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void reloadAudioSettings() { throw DefHit.deny("AudioService.reloadAudioSettings", "android.permission.CAPTURE_AUDIO_HOTWORD"); }
    @Override public void removeAssistantServicesUids(int[] p0) { throw DefHit.deny("AudioService.removeAssistantServicesUids", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int removeDeviceAsNonDefaultForStrategy(int p0, android.media.AudioDeviceAttributes p1) { throw DefHit.deny("AudioService.removeDeviceAsNonDefaultForStrategy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void removeLoudnessCodecInfo(int p0, android.media.LoudnessCodecInfo p1) { /* 本物と同じ答え */ }
    @Override public int removeMixForPolicy(android.media.audiopolicy.AudioPolicyConfig p0, android.media.audiopolicy.IAudioPolicyCallback p1) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public void removeOnDevicesForAttributesChangedListener(android.media.IDevicesForAttributesCallback p0) { /* 本物と同じ答え */ }
    @Override public int removePreferredDevicesForStrategy(int p0) { throw DefHit.deny("AudioService.removePreferredDevicesForStrategy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void removeSpatializerCompatibleAudioDevice(android.media.AudioDeviceAttributes p0) { throw DefHit.deny("AudioService.removeSpatializerCompatibleAudioDevice", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public int removeUidDeviceAffinity(android.media.audiopolicy.IAudioPolicyCallback p0, int p1) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public int removeUserIdDeviceAffinity(android.media.audiopolicy.IAudioPolicyCallback p0, int p1) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public int requestAudioFocusForTest(android.media.AudioAttributes p0, int p1, android.os.IBinder p2, android.media.IAudioFocusDispatcher p3, java.lang.String p4, java.lang.String p5, int p6, int p7, int p8, android.os.IBinder p9) { throw DefHit.deny("AudioService.requestAudioFocusForTest", "android.permission.QUERY_AUDIO_STATE"); }
    @Override public int resetProductStrategiesZoneIdForUser(android.os.UserHandle p0) { throw DefHit.deny("AudioService.resetProductStrategiesZoneIdForUser", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public boolean sendFocusLoss(android.media.AudioFocusInfo p0, android.media.audiopolicy.IAudioPolicyCallback p1) { throw DefHit.deny("AudioService.sendFocusLoss", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void sendFocusLossAndUpdate(android.media.AudioFocusInfo p0, android.media.audiopolicy.IAudioPolicyCallback p1) { throw DefHit.deny("AudioService.sendFocusLossAndUpdate", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setA2dpSuspended(boolean p0) { throw DefHit.deny("AudioService.setA2dpSuspended", "android.permission.BLUETOOTH_STACK"); }
    @Override public void setActiveAssistantServiceUids(int[] p0) { throw DefHit.deny("AudioService.setActiveAssistantServiceUids", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setBluetoothA2dpOn(boolean p0) { DefHit.need("AudioService.setBluetoothA2dpOn", "android.permission.MODIFY_AUDIO_SETTINGS");}
    @Override public void setBluetoothVariableLatencyEnabled(boolean p0) { throw DefHit.deny("AudioService.setBluetoothVariableLatencyEnabled", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setCsd(float p0) { throw DefHit.deny("AudioService.setCsd", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setCsdAsAFeatureEnabled(boolean p0) { throw DefHit.deny("AudioService.setCsdAsAFeatureEnabled", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setDesiredHeadTrackingMode(int p0) { throw DefHit.deny("AudioService.setDesiredHeadTrackingMode", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public int setDeviceAsNonDefaultForStrategy(int p0, android.media.AudioDeviceAttributes p1) { throw DefHit.deny("AudioService.setDeviceAsNonDefaultForStrategy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setDeviceVolume(android.media.VolumeInfo p0, android.media.AudioDeviceAttributes p1, java.lang.String p2) { throw DefHit.deny("AudioService.setDeviceVolume", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setDeviceVolumeBehavior(android.media.AudioDeviceAttributes p0, int p1, java.lang.String p2) { throw DefHit.deny("AudioService.setDeviceVolumeBehavior", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int setFadeManagerConfigurationForFocusLoss(android.media.FadeManagerConfiguration p0) { throw DefHit.deny("AudioService.setFadeManagerConfigurationForFocusLoss", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int setFocusPropertiesForPolicy(int p0, android.media.audiopolicy.IAudioPolicyCallback p1) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public void setFocusRequestResultFromExtPolicy(android.media.AudioFocusInfo p0, int p1, android.media.audiopolicy.IAudioPolicyCallback p2) { /* 本物と同じ答え */ }
    @Override public void setHardeningOverride(int p0) { throw DefHit.deny("AudioService.setHardeningOverride", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int setHdmiSystemAudioSupported(boolean p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public void setHeadTrackerEnabled(boolean p0, android.media.AudioDeviceAttributes p1) { throw DefHit.deny("AudioService.setHeadTrackerEnabled", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void setHomeSoundEffectEnabled(boolean p0) { /* 本物と同じ答え */ }
    @Override public void setInputGainIndex(android.media.AudioDeviceAttributes p0, int p1) { throw DefHit.deny("AudioService.setInputGainIndex", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setLeAudioSuspended(boolean p0) { throw DefHit.deny("AudioService.setLeAudioSuspended", "android.permission.BLUETOOTH_STACK"); }
    @Override public void setMicrophoneMuteFromSwitch(boolean p0) { /* 本物と同じ答え */ }
    @Override public void setMultiAudioFocusEnabled(boolean p0) { throw DefHit.deny("AudioService.setMultiAudioFocusEnabled", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setNavigationRepeatSoundEffectsEnabled(boolean p0) { /* 本物と同じ答え */ }
    @Override public void setNotifAliasRingForTest(boolean p0) { throw DefHit.deny("AudioService.setNotifAliasRingForTest", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setOutputRs2UpperBound(float p0) { throw DefHit.deny("AudioService.setOutputRs2UpperBound", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public int setPreferredDevicesForCapturePreset(int p0, java.util.List<android.media.AudioDeviceAttributes> p1) { throw DefHit.deny("AudioService.setPreferredDevicesForCapturePreset", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int setPreferredDevicesForStrategy(int p0, java.util.List<android.media.AudioDeviceAttributes> p1) { throw DefHit.deny("AudioService.setPreferredDevicesForStrategy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int setProductStrategiesZoneIdForUser(android.os.UserHandle p0, int p1) { throw DefHit.deny("AudioService.setProductStrategiesZoneIdForUser", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setRingtonePlayer(android.media.IRingtonePlayer p0) { throw DefHit.deny("AudioService.setRingtonePlayer", "android.permission.REMOTE_AUDIO_PLAYBACK"); }
    @Override public void setRttEnabled(boolean p0) { throw DefHit.deny("AudioService.setRttEnabled", "android.permission.MODIFY_PHONE_STATE"); }
    @Override public void setSpatializerEnabled(boolean p0) { throw DefHit.deny("AudioService.setSpatializerEnabled", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void setSpatializerGlobalTransform(float[] p0) { throw DefHit.deny("AudioService.setSpatializerGlobalTransform", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void setSpatializerParameter(int p0, byte[] p1) { throw DefHit.deny("AudioService.setSpatializerParameter", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void setStreamVolumeForUid(int p0, int p1, int p2, java.lang.String p3, int p4, int p5, android.os.UserHandle p6, int p7) { throw DefHit.denyMsg("AudioService.setStreamVolumeForUid", "Should only be called from system process"); }
    @Override public void setSupportedSystemUsages(int[] p0) { throw DefHit.deny("AudioService.setSupportedSystemUsages", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void setTestDeviceConnectionState(android.media.AudioDeviceAttributes p0, boolean p1) { throw DefHit.deny("AudioService.setTestDeviceConnectionState", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int setUidDeviceAffinity(android.media.audiopolicy.IAudioPolicyCallback p0, int p1, int[] p2, java.lang.String[] p3) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public int setUserIdDeviceAffinity(android.media.audiopolicy.IAudioPolicyCallback p0, int p1, int[] p2, java.lang.String[] p3) { /* 登録していない音の方針（AudioPolicy）なので失敗 */ return android.media.AudioManager.ERROR; }
    @Override public void setVolumeController(android.media.IVolumeController p0) { throw DefHit.deny("AudioService.setVolumeController", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void setVolumeControllerLongPressTimeoutEnabled(boolean p0) { throw DefHit.deny("AudioService.setVolumeControllerLongPressTimeoutEnabled", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setVolumeForDevice(android.media.VolumeInfo p0, android.media.AudioDeviceAttributes p1, java.lang.String p2) { throw DefHit.deny("AudioService.setVolumeForDevice", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void setVolumePolicy(android.media.VolumePolicy p0) { throw DefHit.deny("AudioService.setVolumePolicy", "android.permission.STATUS_BAR_SERVICE"); }
    @Override public void setWiredDeviceConnectionState(android.media.AudioDeviceAttributes p0, int p1, java.lang.String p2) { throw DefHit.deny("AudioService.setWiredDeviceConnectionState", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void startBluetoothScoVirtualCall(android.os.IBinder p0, android.content.AttributionSource p1) { DefHit.need("AudioService.startBluetoothScoVirtualCall", "android.permission.MODIFY_AUDIO_SETTINGS");}
    @Override public void startLoudnessCodecUpdates(int p0) { /* 本物と同じ答え */ }
    @Override public void stopLoudnessCodecUpdates(int p0) { /* 本物と同じ答え */ }
    @Override public boolean supportsBluetoothVariableLatency() { throw DefHit.deny("AudioService.supportsBluetoothVariableLatency", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void unregisterAudioFocusClient(java.lang.String p0) { /* 本物と同じ答え */ }
    @Override public void unregisterAudioPolicy(android.media.audiopolicy.IAudioPolicyCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterAudioPolicyAsync(android.media.audiopolicy.IAudioPolicyCallback p0) { /* 本物と同じ答え */ }
    @Override public void unregisterAudioServerStateDispatcher(android.media.IAudioServerStateDispatcher p0) { throw DefHit.deny("AudioService.unregisterAudioServerStateDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void unregisterAudioVolumeCallback(android.media.audiopolicy.IAudioVolumeChangeDispatcher p0) { throw DefHit.deny("AudioService.unregisterAudioVolumeCallback", "android.permission.MODIFY_AUDIO_SETTINGS_PRIVILEGED"); }
    @Override public void unregisterCapturePresetDevicesRoleDispatcher(android.media.ICapturePresetDevicesRoleDispatcher p0) { throw DefHit.deny("AudioService.unregisterCapturePresetDevicesRoleDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void unregisterHeadToSoundstagePoseCallback(android.media.ISpatializerHeadToSoundStagePoseCallback p0) { throw DefHit.deny("AudioService.unregisterHeadToSoundstagePoseCallback", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void unregisterLoudnessCodecUpdatesDispatcher(android.media.ILoudnessCodecUpdatesDispatcher p0) { /* 本物と同じ答え */ }
    @Override public void unregisterPlaybackCallback(android.media.IPlaybackConfigDispatcher p0) { /* 本物と同じ答え */ }
    @Override public void unregisterPreferredMixerAttributesDispatcher(android.media.IPreferredMixerAttributesDispatcher p0) { /* 本物と同じ答え */ }
    @Override public void unregisterRecordingCallback(android.media.IRecordingConfigDispatcher p0) { /* 本物と同じ答え */ }
    @Override public void unregisterSpatializerHeadTrackingCallback(android.media.ISpatializerHeadTrackingModeCallback p0) { throw DefHit.deny("AudioService.unregisterSpatializerHeadTrackingCallback", "android.permission.MODIFY_DEFAULT_AUDIO_EFFECTS"); }
    @Override public void unregisterStrategyNonDefaultDevicesDispatcher(android.media.IStrategyNonDefaultDevicesDispatcher p0) { throw DefHit.deny("AudioService.unregisterStrategyNonDefaultDevicesDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void unregisterStrategyPreferredDevicesDispatcher(android.media.IStrategyPreferredDevicesDispatcher p0) { throw DefHit.deny("AudioService.unregisterStrategyPreferredDevicesDispatcher", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public int updateMixingRulesForPolicy(android.media.audiopolicy.AudioMix[] p0, android.media.audiopolicy.AudioMixingRule[] p1, android.media.audiopolicy.IAudioPolicyCallback p2) { throw DefHit.deny("AudioService.updateMixingRulesForPolicy", "android.permission.MODIFY_AUDIO_ROUTING"); }
    @Override public void waitForAudioHandlerBarrier() { /* 本物と同じ答え */ }
}
