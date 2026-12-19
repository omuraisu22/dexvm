package dexvm.sys;

import com.android.internal.app.IVoiceInteractionManagerService;

/** 本物の VoiceInteractionManagerService の代わり（声のアシスタントは無い。Activity の出来事の知らせは受け取るだけ） */
public abstract class VoiceInteractionManagerService extends VoiceInteractionManagerServiceDefaults {
    @Override public void notifyActivityEventChanged(android.os.IBinder activityToken, int type) {}
    // --- step56k: 音声アシスタントからの「画面の中の操作」の頼み。本物は、今の音声アシスタントの会話（session）からしか呼べない
    @Override public void requestDirectActions(android.os.IBinder token, int taskId, android.os.IBinder assistToken, android.os.RemoteCallback cancel, android.os.RemoteCallback result) {
        throw DefHit.deny("VoiceInteractionManagerService.requestDirectActions", "@voice");
    }
    @Override public void performDirectAction(android.os.IBinder token, String actionId, android.os.Bundle args, int taskId, android.os.IBinder assistToken,
            android.os.RemoteCallback cancel, android.os.RemoteCallback result) {
        throw DefHit.deny("VoiceInteractionManagerService.performDirectAction", "@voice");
    }
}
