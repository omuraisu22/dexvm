// RealTracing.swift — 本物の framework の Perfetto（記録の仕組み）の native。DexVM では記録はいつも「していない」。
// 番号（J）を返すものは別々の番号、真偽は false、数は 0、物は null。

extension VM {
    func installRealTracing() {
        let list: [(String, [String])] = [
            ("Landroid/tracing/perfetto/DataSource;", ["nativeCreate(Landroid/tracing/perfetto/DataSource;Ljava/lang/String;)J", "nativeFlushAll(J)V", "nativeGetFinalizer()J", "nativeGetPerfettoDsInstanceIndex(J)I", "nativeGetPerfettoInstanceLocked(JI)Landroid/tracing/perfetto/DataSourceInstance;", "nativePerfettoDsTraceIterateBegin(J)Z", "nativePerfettoDsTraceIterateBreak(J)V", "nativePerfettoDsTraceIterateNext(J)Z", "nativeRegisterDataSource(JIZZZ)V", "nativeReleasePerfettoInstanceLocked(JI)V", "nativeStopDonePerfettoInstanceLocked(JI)V", "nativeWritePackets(J[[B)V"]),
            ("Landroid/tracing/perfetto/Producer;", ["nativePerfettoProducerInit(II)V"]),
            ("Landroid/tracing/perfetto/TracingContext;", ["nativeGetCustomTls(J)Ljava/lang/Object;", "nativeGetIncrementalState(J)Ljava/lang/Object;", "nativeSetCustomTls(JLjava/lang/Object;)V", "nativeSetIncrementalState(JLjava/lang/Object;)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoNativeMemoryCleaner;", ["applyNativeFunction(JJ)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrace$Category;", ["native_delete()J", "native_init(Ljava/lang/String;[Ljava/lang/String;)J", "native_is_enabled(J)Z", "native_register(J)V", "native_unregister(J)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrace;", ["native_activate_trigger(Ljava/lang/String;I)V", "native_get_process_track_uuid()J", "native_get_thread_track_uuid(J)J", "native_register(Z)V", "native_start_session(Z[B)J", "native_stop_session(J)[B"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$Arg;", ["native_delete()J", "native_get_extra_ptr(J)J", "native_init(Ljava/lang/String;)J", "native_set_value_bool(JZ)V", "native_set_value_double(JD)V", "native_set_value_int64(JJ)V", "native_set_value_string(JLjava/lang/String;)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$Counter;", ["native_delete()J", "native_get_extra_ptr(J)J", "native_init()J", "native_set_value_double(JD)V", "native_set_value_int64(JJ)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$CounterTrack;", ["native_delete()J", "native_get_extra_ptr(J)J", "native_init(Ljava/lang/String;J)J"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$Field;", ["native_delete()J", "native_get_extra_ptr(J)J", "native_init()J", "native_set_value_double(JJD)V", "native_set_value_int64(JJJ)V", "native_set_value_string(JJLjava/lang/String;)V", "native_set_value_with_interning(JJLjava/lang/String;J)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$FieldNested;", ["native_add_field(JJ)V", "native_delete()J", "native_get_extra_ptr(J)J", "native_init()J", "native_set_id(JJ)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$Flow;", ["native_delete()J", "native_get_extra_ptr(J)J", "native_init()J", "native_set_process_flow(JJ)V", "native_set_process_terminating_flow(JJ)V"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$NamedTrack;", ["native_delete()J", "native_get_extra_ptr(J)J", "native_init(JLjava/lang/String;J)J"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra$Proto;", ["native_add_field(JJ)V", "native_clear_fields(J)V", "native_delete()J", "native_get_extra_ptr(J)J", "native_init()J"]),
            ("Lcom/android/internal/dev/perfetto/sdk/PerfettoTrackEventExtra;", ["native_add_arg(JJ)V", "native_clear_args(J)V", "native_delete()J", "native_emit(IJLjava/lang/String;J)V", "native_init()J"]),
            ("Lcom/android/internal/protolog/ProtoLogNative;", ["init()V", "log(ILjava/lang/String;JJI[J[Ljava/lang/Object;)V", "log(ILjava/lang/String;Ljava/lang/String;JI[J[Ljava/lang/Object;)V"]),
        ]
        for (c, sigs) in list { for s in sigs { natives[c, default: [:]][s] = VM.quietNative(s) } }
    }

    /// 何もしない native（戻り値の型で決まった値を返す）
    static func quietNative(_ sig: String) -> NativeFn {
        if sig.contains("Finalizer") { return { vm, _ in vm.ret(Int64(0)) } }
        let r = sig[sig.index(after: sig.lastIndex(of: ")")!)...]
        switch r.first {
        case "J": return { vm, _ in vm.ret(RealGfx.newHandle(0)) }
        case "Z": return { vm, _ in vm.ret(false) }
        case "I", "S", "B", "C": return { vm, _ in vm.ret(Int32(0)) }
        case "F": return { vm, _ in vm.ret(Float(0)) }
        case "D": return { vm, _ in vm.ret(Double(0)) }
        case "L", "[": return { vm, _ in vm.ret(nil as VMObject?) }
        default: return { _, _ in }
        }
    }
}
