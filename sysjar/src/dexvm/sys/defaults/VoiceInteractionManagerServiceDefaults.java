package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（VoiceInteractionManagerService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class VoiceInteractionManagerServiceDefaults extends com.android.internal.app.IVoiceInteractionManagerService.Stub {
    protected VoiceInteractionManagerServiceDefaults() { super(); }
    protected VoiceInteractionManagerServiceDefaults(android.os.PermissionEnforcer c0) { super(c0); }
    @Override public boolean activeServiceSupportsAssist() { throw DefHit.deny("VoiceInteractionManagerService.activeServiceSupportsAssist", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public boolean activeServiceSupportsLaunchFromKeyguard() { throw DefHit.deny("VoiceInteractionManagerService.activeServiceSupportsLaunchFromKeyguard", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void clearReadScreenContextRequestDeniedCountForUser(int p0) { throw DefHit.deny("VoiceInteractionManagerService.clearReadScreenContextRequestDeniedCountForUser", "android.permission.MANAGE_READ_SCREEN_CONTEXT_REQUEST"); }
    @Override public void closeSystemDialogs(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public com.android.internal.app.IVoiceInteractionSoundTriggerSession createSoundTriggerSessionAsOriginator(android.media.permission.Identity p0, android.os.IBinder p1, android.hardware.soundtrigger.SoundTrigger.ModuleProperties p2) { throw DefHit.deny("VoiceInteractionManagerService.createSoundTriggerSessionAsOriginator", "@voice"); }
    @Override public int deleteKeyphraseSoundModel(int p0, java.lang.String p1) { throw DefHit.deny("VoiceInteractionManagerService.deleteKeyphraseSoundModel", "android.permission.KEYPHRASE_ENROLLMENT_APPLICATION"); }
    @Override public boolean deliverNewSession(android.os.IBinder p0, android.service.voice.IVoiceInteractionSession p1, com.android.internal.app.IVoiceInteractor p2) { throw DefHit.denyMsg("VoiceInteractionManagerService.deliverNewSession", "deliverNewSession without running voice interaction service"); }
    @Override public void destroyDetector(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void disableVisualQueryDetection() { throw DefHit.deny("VoiceInteractionManagerService.disableVisualQueryDetection", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void enableVisualQueryDetection(com.android.internal.app.IVisualQueryDetectionAttentionListener p0) { throw DefHit.deny("VoiceInteractionManagerService.enableVisualQueryDetection", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void finish(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public boolean getAccessibilityDetectionEnabled() { /* 本物と同じ答え */ return false; }
    @Override public android.content.ComponentName getActiveServiceComponentName() { /* 本物と同じ答え */ return null; }
    @Override public void getActiveServiceSupportedActions(java.util.List<java.lang.String> p0, com.android.internal.app.IVoiceActionCheckCallback p1) { throw DefHit.deny("VoiceInteractionManagerService.getActiveServiceSupportedActions", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public int getDisabledShowContext() { throw DefHit.deny("VoiceInteractionManagerService.getDisabledShowContext", "@voice"); }
    @Override public android.hardware.soundtrigger.KeyphraseMetadata getEnrolledKeyphraseMetadata(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("VoiceInteractionManagerService.getEnrolledKeyphraseMetadata", "@voice"); }
    @Override public android.hardware.soundtrigger.SoundTrigger.KeyphraseSoundModel getKeyphraseSoundModel(int p0, java.lang.String p1) { throw DefHit.deny("VoiceInteractionManagerService.getKeyphraseSoundModel", "android.permission.KEYPHRASE_ENROLLMENT_APPLICATION"); }
    @Override public int getReadScreenContextRequestState(int p0) { throw DefHit.deny("VoiceInteractionManagerService.getReadScreenContextRequestState", "android.permission.MANAGE_READ_SCREEN_CONTEXT_REQUEST"); }
    @Override public int getUserDisabledShowContext() { throw DefHit.deny("VoiceInteractionManagerService.getUserDisabledShowContext", "@voice"); }
    @Override public void hideCurrentSession() { throw DefHit.deny("VoiceInteractionManagerService.hideCurrentSession", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public boolean hideSessionFromSession(android.os.IBinder p0) { /* 本物と同じ答え */ return false; }
    @Override public void incrementReadScreenContextRequestDeniedCountForUser(int p0) { throw DefHit.deny("VoiceInteractionManagerService.incrementReadScreenContextRequestDeniedCountForUser", "android.permission.MANAGE_READ_SCREEN_CONTEXT_REQUEST"); }
    @Override public void initAndVerifyDetector(android.media.permission.Identity p0, android.os.PersistableBundle p1, android.os.SharedMemory p2, android.os.IBinder p3, com.android.internal.app.IHotwordRecognitionStatusCallback p4, int p5) { throw DefHit.deny("VoiceInteractionManagerService.initAndVerifyDetector", "android.permission.MANAGE_HOTWORD_DETECTION"); }
    @Override public boolean isEnrolledForKeyphrase(int p0, java.lang.String p1) { throw DefHit.deny("VoiceInteractionManagerService.isEnrolledForKeyphrase", "@voice"); }
    @Override public boolean isSessionRunning() { throw DefHit.deny("VoiceInteractionManagerService.isSessionRunning", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void launchVoiceAssistFromKeyguard() { throw DefHit.deny("VoiceInteractionManagerService.launchVoiceAssistFromKeyguard", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public java.util.List<android.hardware.soundtrigger.SoundTrigger.ModuleProperties> listModuleProperties(android.media.permission.Identity p0) { throw DefHit.deny("VoiceInteractionManagerService.listModuleProperties", "@voice"); }
    @Override public void onLockscreenShown() { throw DefHit.deny("VoiceInteractionManagerService.onLockscreenShown", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void registerAccessibilityDetectionSettingsListener(com.android.internal.app.IVoiceInteractionAccessibilitySettingsListener p0) { /* 本物と同じ答え */ }
    @Override public void registerVoiceInteractionSessionListener(com.android.internal.app.IVoiceInteractionSessionListener p0) { throw DefHit.deny("VoiceInteractionManagerService.registerVoiceInteractionSessionListener", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void setDisabled(boolean p0) { throw DefHit.deny("VoiceInteractionManagerService.setDisabled", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void setDisabledShowContext(int p0) { throw DefHit.deny("VoiceInteractionManagerService.setDisabledShowContext", "@voice"); }
    @Override public void setInvocationEffectEnabled(boolean p0) { throw DefHit.deny("VoiceInteractionManagerService.setInvocationEffectEnabled", "@voice"); }
    @Override public void setKeepAwake(android.os.IBinder p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void setModelDatabaseForTestEnabled(boolean p0, android.os.IBinder p1) { throw DefHit.deny("VoiceInteractionManagerService.setModelDatabaseForTestEnabled", "android.permission.MANAGE_VOICE_KEYPHRASES"); }
    @Override public void setSessionWindowVisible(android.os.IBinder p0, boolean p1) { /* 本物と同じ答え */ }
    @Override public void setUiHints(android.os.Bundle p0) { throw DefHit.deny("VoiceInteractionManagerService.setUiHints", "@voice"); }
    @Override public void showSession(android.os.Bundle p0, int p1, java.lang.String p2) { throw DefHit.deny("VoiceInteractionManagerService.showSession", "@voice"); }
    @Override public boolean showSessionForActiveService(android.os.Bundle p0, int p1, java.lang.String p2, com.android.internal.app.IVoiceInteractionSessionShowCallback p3, android.os.IBinder p4) { throw DefHit.deny("VoiceInteractionManagerService.showSessionForActiveService", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public boolean showSessionFromSession(android.os.IBinder p0, android.os.Bundle p1, int p2, java.lang.String p3) { /* 本物と同じ答え */ return false; }
    @Override public void shutdownHotwordDetectionService() { throw DefHit.deny("VoiceInteractionManagerService.shutdownHotwordDetectionService", "@voice"); }
    @Override public int startAssistantActivity(android.os.IBinder p0, android.content.Intent p1, java.lang.String p2, java.lang.String p3, android.os.Bundle p4) { /* 声の係が動いていないので本物も START_CANCELED */ return android.app.ActivityManager.START_CANCELED; }
    @Override public void startListeningFromExternalSource(android.os.ParcelFileDescriptor p0, android.media.AudioFormat p1, android.os.PersistableBundle p2, android.os.IBinder p3, android.service.voice.IMicrophoneHotwordDetectionVoiceInteractionCallback p4) { throw DefHit.deny("VoiceInteractionManagerService.startListeningFromExternalSource", "@voice"); }
    @Override public void startListeningFromMic(android.media.AudioFormat p0, android.service.voice.IMicrophoneHotwordDetectionVoiceInteractionCallback p1) { throw DefHit.deny("VoiceInteractionManagerService.startListeningFromMic", "@voice"); }
    @Override public void startListeningVisibleActivityChanged(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void startPerceiving(android.service.voice.IVisualQueryDetectionVoiceInteractionCallback p0) { throw DefHit.deny("VoiceInteractionManagerService.startPerceiving", "@voice"); }
    @Override public int startVoiceActivity(android.os.IBinder p0, android.content.Intent p1, java.lang.String p2, java.lang.String p3) { /* 声の係が動いていないので本物も START_CANCELED */ return android.app.ActivityManager.START_CANCELED; }
    @Override public void stopListeningFromMic() { throw DefHit.deny("VoiceInteractionManagerService.stopListeningFromMic", "@voice"); }
    @Override public void stopListeningVisibleActivityChanged(android.os.IBinder p0) { /* 本物と同じ答え */ }
    @Override public void stopPerceiving() { throw DefHit.deny("VoiceInteractionManagerService.stopPerceiving", "@voice"); }
    @Override public void subscribeVisualQueryRecognitionStatus(com.android.internal.app.IVisualQueryRecognitionStatusListener p0) { throw DefHit.deny("VoiceInteractionManagerService.subscribeVisualQueryRecognitionStatus", "android.permission.ACCESS_VOICE_INTERACTION_SERVICE"); }
    @Override public void triggerHardwareRecognitionEventForTest(android.hardware.soundtrigger.SoundTrigger.KeyphraseRecognitionEvent p0, com.android.internal.app.IHotwordRecognitionStatusCallback p1) { throw DefHit.deny("VoiceInteractionManagerService.triggerHardwareRecognitionEventForTest", "@voice"); }
    @Override public void unregisterAccessibilityDetectionSettingsListener(com.android.internal.app.IVoiceInteractionAccessibilitySettingsListener p0) { /* 本物と同じ答え */ }
    @Override public int updateKeyphraseSoundModel(android.hardware.soundtrigger.SoundTrigger.KeyphraseSoundModel p0) { throw DefHit.deny("VoiceInteractionManagerService.updateKeyphraseSoundModel", "android.permission.KEYPHRASE_ENROLLMENT_APPLICATION"); }
    @Override public void updateState(android.os.PersistableBundle p0, android.os.SharedMemory p1, android.os.IBinder p2) { throw DefHit.deny("VoiceInteractionManagerService.updateState", "android.permission.MANAGE_HOTWORD_DETECTION"); }
}
