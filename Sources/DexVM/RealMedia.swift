// RealMedia.swift — 本物の framework の音・センサーのネイティブ（実モード）
// iPad の DexVM にはまだ Android の音の仕組み（AudioFlinger）もセンサーもない。
// ここでは「音を鳴らさずに動くふり」「センサーは 1 つも無い」にして、アプリが落ちないようにする。

extension VM {
    func installRealMedia() {
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives[c, default: [:]][sig] = f }
        func quiet(_ cls: String, _ sigs: [String]) {
            for sig in sigs {
                let ret = sig[sig.index(after: sig.lastIndex(of: ")")!)...]
                if ret.hasPrefix("[") {
                    let t = String(ret)
                    n(cls, sig) { vm, _ in vm.ret(try vm.newArray(t, 0)) }
                } else if ret.hasPrefix("L") {
                    n(cls, sig) { vm, _ in vm.ret(nil as VMObject?) }
                } else {
                    n(cls, sig) { vm, _ in vm.retP = 0 }
                }
            }
        }
        nonisolated(unsafe) var nextId: Int64 = 0
        func id() -> Int64 { nextId += 1; return nextId }

        // MediaPlayer: 準備も再生も「何もしない」。長さ 0・再生中でない
        let MP = "Landroid/media/MediaPlayer;"
        quiet(MP, [
            "_getAudioStreamType()I", "_notifyAt(J)V", "_pause()V", "_prepare(Landroid/os/Parcel;)I", "_prepareAsync(Landroid/os/Parcel;)I",
            "_prepareDrm([B[B)V", "_release()V", "_releaseDrm()V", "_reset()V", "_seekTo(JI)V", "_setAudioStreamType(I)V",
            "_setAuxEffectSendLevel(F)V", "_setDataSource(Landroid/media/MediaDataSource;)V", "_setDataSource(Ljava/io/FileDescriptor;JJ)V",
            "_setVideoSurface(Landroid/view/Surface;)V", "_setVolume(FF)V", "_start()V", "_stop()V",
            "nativeSetDataSource(Landroid/os/IBinder;Ljava/lang/String;[Ljava/lang/String;[Ljava/lang/String;)V",
            "native_applyVolumeShaper(Landroid/media/VolumeShaper$Configuration;Landroid/media/VolumeShaper$Operation;)I",
            "native_enableDeviceCallback(Z)V", "native_finalize()V", "native_getMetadata(ZZLandroid/os/Parcel;)Z",
            "native_getMetrics()Landroid/os/PersistableBundle;", "native_getRoutedDeviceIds()[I",
            "native_getVolumeShaperState(I)Landroid/media/VolumeShaper$State;", "native_init()V", "native_invoke(Landroid/os/Parcel;Landroid/os/Parcel;)I",
            "native_pullBatteryData(Landroid/os/Parcel;)I", "native_setAudioSessionId(I)V", "native_setMetadataFilter(Landroid/os/Parcel;)I",
            "native_setOutputDevice(I)Z", "native_setRetransmitEndpoint(Ljava/lang/String;I)I", "native_setup(Ljava/lang/Object;Landroid/os/Parcel;I)V",
            "setParameter(ILandroid/os/Parcel;)Z", "attachAuxEffect(I)V", "getCurrentPosition()I", "getDuration()I",
            "getPlaybackParams()Landroid/media/PlaybackParams;", "getSyncParams()Landroid/media/SyncParams;", "getVideoHeight()I", "getVideoWidth()I",
            "isLooping()Z", "isPlaying()Z", "setLooping(Z)V", "setNextMediaPlayer(Landroid/media/MediaPlayer;)V",
            "setPlaybackParams(Landroid/media/PlaybackParams;)V", "setSyncParams(Landroid/media/SyncParams;)V",
        ])
        n(MP, "getAudioSessionId()I") { vm, _ in vm.ret(Int32(1)) }

        // SoundPool: 読み込み・再生は番号だけ返す（音は出ない）
        let SP = "Landroid/media/SoundPool;"
        quiet(SP, [
            "_mute(Z)V", "_setVolume(IFF)V", "native_release()V", "native_setup(ILjava/lang/Object;Ljava/lang/String;)I",
            "autoPause()V", "autoResume()V", "pause(I)V", "resume(I)V", "setLoop(II)V", "setPriority(II)V", "setRate(IF)V", "stop(I)V",
        ])
        n(SP, "_load(Ljava/io/FileDescriptor;JJI)I") { vm, _ in vm.ret(Int32(truncatingIfNeeded: id())) }
        n(SP, "_play(IFFIIFI)I") { vm, _ in vm.ret(Int32(truncatingIfNeeded: id())) }
        n(SP, "unload(I)Z") { vm, _ in vm.ret(Int32(1)) }

        // ToneGenerator: 鳴らしたことにする
        let TG = "Landroid/media/ToneGenerator;"
        quiet(TG, ["native_finalize()V", "native_setup(IILjava/lang/String;)V", "release()V", "stopTone()V"])
        n(TG, "getAudioSessionId()I") { vm, _ in vm.ret(Int32(1)) }
        n(TG, "startTone(II)Z") { vm, _ in vm.ret(Int32(1)) }

        // センサー: 1 つも無い端末として振る舞う
        let SM = "Landroid/hardware/SystemSensorManager;"
        quiet(SM, [
            "nativeClassInit()V", "nativeConfigDirectChannel(JIII)I", "nativeCreateDirectChannel(JIJIILandroid/hardware/HardwareBuffer;)I",
            "nativeDestroyDirectChannel(JI)V", "nativeGetDefaultDeviceSensorAtIndex(JLandroid/hardware/Sensor;I)Z",
            "nativeGetDynamicSensors(JLjava/util/List;)V", "nativeGetRuntimeSensors(JILjava/util/List;)V", "nativeGetSensorAtIndex(JLandroid/hardware/Sensor;I)Z",
            "nativeIsDataInjectionEnabled(J)Z", "nativeIsHalBypassReplayDataInjectionEnabled(J)Z", "nativeIsReplayDataInjectionEnabled(J)Z",
            "nativeRegisterClientListener(JLandroid/os/IBinder;)V", "nativeSetOperationParameter(JII[F[I)I",
        ])
        n(SM, "nativeCreate(Ljava/lang/String;)J") { vm, _ in vm.ret(Int64(0x5e50)) }
        let EQ = "Landroid/hardware/SystemSensorManager$BaseEventQueue;"
        quiet(EQ, [
            "nativeDestroySensorEventQueue(J)V", "nativeDisableSensor(JI)I", "nativeEnableSensor(JIII)I", "nativeFlushSensor(J)I",
            "nativeInjectSensorData(JI[FIJ)I",
        ])
        n(EQ, "nativeInitBaseEventQueue(JLjava/lang/ref/WeakReference;Landroid/os/MessageQueue;Ljava/lang/String;ILjava/lang/String;Ljava/lang/String;)J") { vm, _ in
            vm.ret(id() + 0x5e60)
        }
    }
}
