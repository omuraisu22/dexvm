// RealKeys.swift — キーの表（本物では libinput の KeyCharacterMap.cpp・InputEventLabels）と KeyEvent・KeyCharacterMap の native。
// 文字の表は本物の端末の /system/usr/keychars/*.kcm（Virtual.kcm など）をそのまま読む。

final class SKeyCharMap {
    struct Behavior { var meta: Int32; var ch: UInt16 = 0; var fallback: Int32 = 0; var replace: Int32 = 0 }
    struct Key { var label: UInt16 = 0; var number: UInt16 = 0; var behaviors: [Behavior] = [] }   // behaviors は後に書いたものが先
    var type: Int32 = 0          // 1 NUMERIC 2 PREDICTIVE 3 ALPHA 4 FULL 5 SPECIAL_FUNCTION
    var keys: [Int32: Key] = [:]
    var keyOrder: [Int32] = []

    static let names: [String] = ["UNKNOWN", "SOFT_LEFT", "SOFT_RIGHT", "HOME", "BACK", "CALL", "ENDCALL", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "STAR", "POUND", "DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT", "DPAD_CENTER", "VOLUME_UP", "VOLUME_DOWN", "POWER", "CAMERA", "CLEAR", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "COMMA", "PERIOD", "ALT_LEFT", "ALT_RIGHT", "SHIFT_LEFT", "SHIFT_RIGHT", "TAB", "SPACE", "SYM", "EXPLORER", "ENVELOPE", "ENTER", "DEL", "GRAVE", "MINUS", "EQUALS", "LEFT_BRACKET", "RIGHT_BRACKET", "BACKSLASH", "SEMICOLON", "APOSTROPHE", "SLASH", "AT", "NUM", "HEADSETHOOK", "FOCUS", "PLUS", "MENU", "NOTIFICATION", "SEARCH", "MEDIA_PLAY_PAUSE", "MEDIA_STOP", "MEDIA_NEXT", "MEDIA_PREVIOUS", "MEDIA_REWIND", "MEDIA_FAST_FORWARD", "MUTE", "PAGE_UP", "PAGE_DOWN", "PICTSYMBOLS", "SWITCH_CHARSET", "BUTTON_A", "BUTTON_B", "BUTTON_C", "BUTTON_X", "BUTTON_Y", "BUTTON_Z", "BUTTON_L1", "BUTTON_R1", "BUTTON_L2", "BUTTON_R2", "BUTTON_THUMBL", "BUTTON_THUMBR", "BUTTON_START", "BUTTON_SELECT", "BUTTON_MODE", "ESCAPE", "FORWARD_DEL", "CTRL_LEFT", "CTRL_RIGHT", "CAPS_LOCK", "SCROLL_LOCK", "META_LEFT", "META_RIGHT", "FUNCTION", "SYSRQ", "BREAK", "MOVE_HOME", "MOVE_END", "INSERT", "FORWARD", "MEDIA_PLAY", "MEDIA_PAUSE", "MEDIA_CLOSE", "MEDIA_EJECT", "MEDIA_RECORD", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12", "NUM_LOCK", "NUMPAD_0", "NUMPAD_1", "NUMPAD_2", "NUMPAD_3", "NUMPAD_4", "NUMPAD_5", "NUMPAD_6", "NUMPAD_7", "NUMPAD_8", "NUMPAD_9", "NUMPAD_DIVIDE", "NUMPAD_MULTIPLY", "NUMPAD_SUBTRACT", "NUMPAD_ADD", "NUMPAD_DOT", "NUMPAD_COMMA", "NUMPAD_ENTER", "NUMPAD_EQUALS", "NUMPAD_LEFT_PAREN", "NUMPAD_RIGHT_PAREN", "VOLUME_MUTE", "INFO", "CHANNEL_UP", "CHANNEL_DOWN", "ZOOM_IN", "ZOOM_OUT", "TV", "WINDOW", "GUIDE", "DVR", "BOOKMARK", "CAPTIONS", "SETTINGS", "TV_POWER", "TV_INPUT", "STB_POWER", "STB_INPUT", "AVR_POWER", "AVR_INPUT", "PROG_RED", "PROG_GREEN", "PROG_YELLOW", "PROG_BLUE", "APP_SWITCH", "BUTTON_1", "BUTTON_2", "BUTTON_3", "BUTTON_4", "BUTTON_5", "BUTTON_6", "BUTTON_7", "BUTTON_8", "BUTTON_9", "BUTTON_10", "BUTTON_11", "BUTTON_12", "BUTTON_13", "BUTTON_14", "BUTTON_15", "BUTTON_16", "LANGUAGE_SWITCH", "MANNER_MODE", "3D_MODE", "CONTACTS", "CALENDAR", "MUSIC", "CALCULATOR", "ZENKAKU_HANKAKU", "EISU", "MUHENKAN", "HENKAN", "KATAKANA_HIRAGANA", "YEN", "RO", "KANA", "ASSIST", "BRIGHTNESS_DOWN", "BRIGHTNESS_UP", "MEDIA_AUDIO_TRACK", "SLEEP", "WAKEUP", "PAIRING", "MEDIA_TOP_MENU", "11", "12", "LAST_CHANNEL", "TV_DATA_SERVICE", "VOICE_ASSIST", "TV_RADIO_SERVICE", "TV_TELETEXT", "TV_NUMBER_ENTRY", "TV_TERRESTRIAL_ANALOG", "TV_TERRESTRIAL_DIGITAL", "TV_SATELLITE", "TV_SATELLITE_BS", "TV_SATELLITE_CS", "TV_SATELLITE_SERVICE", "TV_NETWORK", "TV_ANTENNA_CABLE", "TV_INPUT_HDMI_1", "TV_INPUT_HDMI_2", "TV_INPUT_HDMI_3", "TV_INPUT_HDMI_4", "TV_INPUT_COMPOSITE_1", "TV_INPUT_COMPOSITE_2", "TV_INPUT_COMPONENT_1", "TV_INPUT_COMPONENT_2", "TV_INPUT_VGA_1", "TV_AUDIO_DESCRIPTION", "TV_AUDIO_DESCRIPTION_MIX_UP", "TV_AUDIO_DESCRIPTION_MIX_DOWN", "TV_ZOOM_MODE", "TV_CONTENTS_MENU", "TV_MEDIA_CONTEXT_MENU", "TV_TIMER_PROGRAMMING", "HELP", "NAVIGATE_PREVIOUS", "NAVIGATE_NEXT", "NAVIGATE_IN", "NAVIGATE_OUT", "STEM_PRIMARY", "STEM_1", "STEM_2", "STEM_3", "DPAD_UP_LEFT", "DPAD_DOWN_LEFT", "DPAD_UP_RIGHT", "DPAD_DOWN_RIGHT", "MEDIA_SKIP_FORWARD", "MEDIA_SKIP_BACKWARD", "MEDIA_STEP_FORWARD", "MEDIA_STEP_BACKWARD", "SOFT_SLEEP", "CUT", "COPY", "PASTE", "SYSTEM_NAVIGATION_UP", "SYSTEM_NAVIGATION_DOWN", "SYSTEM_NAVIGATION_LEFT", "SYSTEM_NAVIGATION_RIGHT", "ALL_APPS", "REFRESH", "THUMBS_UP", "THUMBS_DOWN", "PROFILE_SWITCH", "VIDEO_APP_1", "VIDEO_APP_2", "VIDEO_APP_3", "VIDEO_APP_4", "VIDEO_APP_5", "VIDEO_APP_6", "VIDEO_APP_7", "VIDEO_APP_8", "FEATURED_APP_1", "FEATURED_APP_2", "FEATURED_APP_3", "FEATURED_APP_4", "DEMO_APP_1", "DEMO_APP_2", "DEMO_APP_3", "DEMO_APP_4", "KEYBOARD_BACKLIGHT_DOWN", "KEYBOARD_BACKLIGHT_UP", "KEYBOARD_BACKLIGHT_TOGGLE", "STYLUS_BUTTON_PRIMARY", "STYLUS_BUTTON_SECONDARY", "STYLUS_BUTTON_TERTIARY", "STYLUS_BUTTON_TAIL", "RECENT_APPS", "MACRO_1", "MACRO_2", "MACRO_3", "MACRO_4", ]
    nonisolated(unsafe) static var nameIndex: [String: Int32] = {
        var d: [String: Int32] = [:]
        for (i, n) in names.enumerated() { d[n] = Int32(i) }
        return d
    }()
    static let modifiers: [String: Int32] = [
        "shift": 0x1, "lshift": 0x40, "rshift": 0x80, "alt": 0x2, "lalt": 0x10, "ralt": 0x20,
        "ctrl": 0x1000, "lctrl": 0x2000, "rctrl": 0x4000, "meta": 0x10000, "lmeta": 0x20000, "rmeta": 0x40000,
        "sym": 0x4, "fn": 0x8, "capslock": 0x100000, "numlock": 0x200000, "scrolllock": 0x400000,
    ]

    /// .kcm の文字を読む（本物の KeyCharacterMap::Parser と同じ書き方）
    init(text: String) throws {
        var toks: [String] = []
        // 字句: 'x'（\uXXXX・\n など）・{ } ・ : ・ , ・ 単語。# から行末は注釈
        let cs = Array(text.unicodeScalars)
        var i = 0
        while i < cs.count {
            let c = cs[i]
            if c == "#" { while i < cs.count && cs[i] != "\n" { i += 1 }; continue }
            if c == " " || c == "\t" || c == "\n" || c == "\r" { i += 1; continue }
            if c == "{" || c == "}" || c == ":" || c == "," { toks.append(String(c)); i += 1; continue }
            if c == "'" {
                var s = "'"; i += 1
                while i < cs.count && cs[i] != "'" {
                    if cs[i] == "\\" && i + 1 < cs.count { s.unicodeScalars.append(cs[i]); i += 1 }
                    s.unicodeScalars.append(cs[i]); i += 1
                }
                i += 1; toks.append(s + "'"); continue
            }
            var w = ""
            while i < cs.count, !" \t\n\r{}:,#'".unicodeScalars.contains(cs[i]) { w.unicodeScalars.append(cs[i]); i += 1 }
            toks.append(w)
        }
        func charOf(_ t: String) -> UInt16? {
            guard t.hasPrefix("'"), t.hasSuffix("'"), t.count >= 3 else { return nil }
            let body = Array(t.dropFirst().dropLast())
            if body[0] != "\\" { return body[0].utf16.first }
            guard body.count >= 2 else { return nil }
            switch body[1] {
            case "n": return 10
            case "t": return 9
            case "0": return 0
            case "u": return UInt16(String(body[2...]), radix: 16)
            default: return body[1].utf16.first
            }
        }
        var p = 0
        func next() -> String { defer { p += 1 }; return p < toks.count ? toks[p] : "" }
        while p < toks.count {
            let t = next()
            switch t {
            case "type":
                switch next() { case "NUMERIC": type = 1; case "PREDICTIVE": type = 2; case "ALPHA": type = 3; case "FULL": type = 4; case "SPECIAL_FUNCTION": type = 5; case "OVERLAY": type = 6; default: type = 4 }
            case "map":
                _ = next(); _ = next(); _ = next()   // map key <scan> <code>（使わない）
            case "key":
                let name = next()
                guard let code = SKeyCharMap.nameIndex[name] else { throw KCMError(msg: "知らないキー " + name) }
                guard next() == "{" else { throw KCMError(msg: "{ が無い") }
                var key = Key()
                while p < toks.count {
                    var t2 = next()
                    if t2 == "}" { break }
                    // 属性の並び: a, b+c, … :
                    var props: [String] = [t2]
                    while true { let s = next(); if s == ":" { break }; if s != "," { props.append(s) }; t2 = s }
                    // 動き: 'c' | none | fallback NAME | replace NAME（いくつか並べてよい）
                    var beh = Behavior(meta: 0)
                    var labelCh: UInt16? = nil
                    while p < toks.count {
                        let v = toks[p]
                        if let ch = charOf(v) { beh.ch = ch; labelCh = ch; p += 1 }
                        else if v == "none" { p += 1 }
                        else if v == "fallback" { p += 1; beh.fallback = SKeyCharMap.nameIndex[next()] ?? 0 }
                        else if v == "replace" { p += 1; beh.replace = SKeyCharMap.nameIndex[next()] ?? 0 }
                        else { break }
                    }
                    for pr in props {
                        if pr == "label" { key.label = labelCh ?? 0; continue }
                        if pr == "number" { key.number = labelCh ?? 0; continue }
                        var meta: Int32 = 0
                        if pr != "base" {
                            for m in pr.split(separator: "+") { meta |= SKeyCharMap.modifiers[String(m)] ?? 0 }
                        }
                        var b = beh; b.meta = meta
                        key.behaviors.insert(b, at: 0)
                    }
                }
                if keys[code] == nil { keyOrder.append(code) }
                keys[code] = key
            default:
                break
            }
        }
    }
    init(empty: Int32) { type = empty == -1 ? 4 : 3 }

    static func matches(_ ev: Int32, _ bm: Int32) -> Bool {
        if (ev & bm) != bm { return false }
        let exact: Int32 = 0x1000 | 0x2000 | 0x4000 | 0x10000 | 0x20000 | 0x40000
        var un = ev & ~bm & exact
        if bm & 0x1000 != 0 { un &= ~(0x2000 | 0x4000) }
        if bm & (0x2000 | 0x4000) != 0 { un &= ~0x1000 }
        if bm & 0x10000 != 0 { un &= ~(0x20000 | 0x40000) }
        if bm & (0x20000 | 0x40000) != 0 { un &= ~0x10000 }
        return un == 0
    }
    func behavior(_ code: Int32, _ meta: Int32) -> Behavior? {
        keys[code]?.behaviors.first { SKeyCharMap.matches(meta, $0.meta) }
    }
    func character(_ code: Int32, _ meta: Int32) -> UInt16 { behavior(code, meta)?.ch ?? 0 }
    func match(_ code: Int32, _ chars: [UInt16], _ meta: Int32) -> UInt16 {
        guard let k = keys[code] else { return 0 }
        var result: UInt16 = 0
        for b in k.behaviors where b.ch != 0 {
            if chars.contains(b.ch) {
                result = b.ch
                if (b.meta & meta) == b.meta { return result }
            }
        }
        return result
    }
    /// この文字を出すキーとメタの状態
    func find(_ ch: UInt16) -> (Int32, Int32)? {
        for code in keyOrder { if let b = keys[code]?.behaviors.first(where: { $0.ch == ch }) { return (code, b.meta) } }
        return nil
    }
}
struct KCMError: Error, CustomStringConvertible { let msg: String; var description: String { "kcm: " + msg } }

extension VM {
    /// KeyCharacterMap（Java）を作る
    func javaKeyCharacterMap(_ m: SKeyCharMap) throws -> VMObject {
        let c = try findClass("Landroid/view/KeyCharacterMap;"); try ensureInit(c)
        let o = newObject(c)
        _ = try invoke(c.findMethod("<init>(J)V")!, args: [.ref(o), .int(RealGfx.newHandle(m)), .int(0)])
        return o
    }

    func installRealKeys() {
        let KCM = "Landroid/view/KeyCharacterMap;", KE = "Landroid/view/KeyEvent;"
        func n(_ c: String, _ sig: String, _ f: @escaping NativeFn) { natives[c, default: [:]][sig] = f }
        func map(_ vm: VM, _ a: Int) -> SKeyCharMap? { RealGfx.handles[vm.aJ(a, 0)] as? SKeyCharMap }

        // にせのシステム（InputManagerService）が端末の .kcm を読む
        n("Ldexvm/sys/Sys;", "loadKeyCharacterMap(Ljava/lang/String;)Landroid/view/KeyCharacterMap;") { vm, a in
            let path = try vm.toJavaString(vm.aR(a, 0))
            guard let b = vm.readSystemFile(path) else { vm.log("[keys] \(path) がありません"); vm.ret(try vm.javaKeyCharacterMap(SKeyCharMap(empty: -1))); return }
            vm.ret(try vm.javaKeyCharacterMap(try SKeyCharMap(text: String(decoding: b, as: UTF8.self))))
        }

        n(KCM, "nativeObtainEmptyKeyCharacterMap(I)Landroid/view/KeyCharacterMap;") { vm, a in vm.ret(try vm.javaKeyCharacterMap(SKeyCharMap(empty: vm.aI(a, 0)))) }
        n(KCM, "nativeObtainMapWithOverlay(JLjava/lang/String;Ljava/lang/String;)Landroid/view/KeyCharacterMap;") { vm, a in
            vm.ret(try vm.javaKeyCharacterMap(map(vm, a) ?? SKeyCharMap(empty: -1)))
        }
        n(KCM, "nativeDispose(J)V") { _, _ in }
        n(KCM, "nativeEquals(JJ)Z") { vm, a in
            let x = RealGfx.handles[vm.aJ(a, 0)] as? SKeyCharMap, y = RealGfx.handles[vm.aJ(a, 2)] as? SKeyCharMap
            vm.ret(x != nil && x === y)
        }
        n(KCM, "nativeReadFromParcel(Landroid/os/Parcel;)J") { vm, a in
            guard let p = vm.aR(a, 0) else { vm.ret(Int64(0)); return }
            try vm.invokeVirtual(p, "readLong()J"); vm.ret(vm.retP)
        }
        n(KCM, "nativeWriteToParcel(JLandroid/os/Parcel;)V") { vm, a in
            guard let p = vm.aR(a, 2) else { return }
            try vm.invokeVirtual(p, "writeLong(J)V", args: [.int(vm.aJ(a, 0)), .int(0)])
        }
        n(KCM, "nativeGetCharacter(JII)C") { vm, a in vm.ret(Int32(map(vm, a)?.character(vm.aI(a, 2), vm.aI(a, 3)) ?? 0)) }
        n(KCM, "nativeGetDisplayLabel(JI)C") { vm, a in vm.ret(Int32(map(vm, a)?.keys[vm.aI(a, 2)]?.label ?? 0)) }
        n(KCM, "nativeGetNumber(JI)C") { vm, a in vm.ret(Int32(map(vm, a)?.keys[vm.aI(a, 2)]?.number ?? 0)) }
        n(KCM, "nativeGetKeyboardType(J)I") { vm, a in vm.ret(map(vm, a)?.type ?? 4) }
        n(KCM, "nativeGetMappedKey(JI)I") { vm, a in vm.ret(vm.aI(a, 2)) }
        n(KCM, "nativeGetMatch(JI[CI)C") { vm, a in
            let chars = ((vm.aR(a, 3) as? VMArray)?.p ?? []).map { UInt16(truncatingIfNeeded: $0) }
            vm.ret(Int32(map(vm, a)?.match(vm.aI(a, 2), chars, vm.aI(a, 4)) ?? 0))
        }
        n(KCM, "nativeGetFallbackAction(JIILandroid/view/KeyCharacterMap$FallbackAction;)Z") { vm, a in
            let meta = vm.aI(a, 3)
            guard let b = map(vm, a)?.behavior(vm.aI(a, 2), meta), b.fallback != 0, let fa = vm.aR(a, 4) else { vm.ret(false); return }
            vm.setFieldI(fa, "keyCode", b.fallback)
            vm.setFieldI(fa, "metaState", meta & ~b.meta)
            vm.ret(true)
        }
        // 文字列 → キーの出来事（メタのキーを押す → キーを押す・離す → メタを離す）
        n(KCM, "nativeGetEvents(J[C)[Landroid/view/KeyEvent;") { vm, a in
            guard let m = map(vm, a), let arr = vm.aR(a, 2) as? VMArray else { vm.ret(nil as VMObject?); return }
            let kec = try vm.findClass(KE); try vm.ensureInit(kec)
            let ctor = kec.findMethod("<init>(JJIIIIIIII)V")!
            let now = vm.javaNanos() / 1_000_000
            var evs: [VMObject] = []
            func ev(_ action: Int32, _ code: Int32, _ meta: Int32) throws {
                let o = vm.newObject(kec)
                _ = try vm.invoke(ctor, args: [.ref(o), .int(now), .int(0), .int(now), .int(0), .int(Int64(action)), .int(Int64(code)), .int(0),
                                               .int(Int64(meta)), .int(-1), .int(0), .int(Int64(0x2 | 0x8)), .int(0x101)])
                evs.append(o)
            }
            let mods: [(Int32, Int32)] = [(0x1, 59), (0x2, 57), (0x1000, 113), (0x10000, 117)]   // shift・alt・ctrl・meta の左のキー
            for v in arr.p {
                guard let (code, meta) = m.find(UInt16(truncatingIfNeeded: v)) else { vm.ret(nil as VMObject?); return }
                var cur: Int32 = 0
                for (bit, k) in mods where meta & bit != 0 { cur |= bit; try ev(0, k, cur) }
                try ev(0, code, meta); try ev(1, code, meta)
                for (bit, k) in mods.reversed() where meta & bit != 0 { cur &= ~bit; try ev(1, k, cur) }
            }
            let out = try vm.newArray("[Landroid/view/KeyEvent;", evs.count)
            for (i, e) in evs.enumerated() { out.r[i] = e }
            vm.ret(out)
        }

        // KeyEvent
        n(KE, "nativeKeyCodeToString(I)Ljava/lang/String;") { vm, a in
            let c = Int(vm.aI(a, 0))
            if c >= 0 && c < SKeyCharMap.names.count { vm.ret(SKeyCharMap.names[c]) } else { vm.ret(nil as VMObject?) }
        }
        n(KE, "nativeKeyCodeFromString(Ljava/lang/String;)I") { vm, a in
            vm.ret(SKeyCharMap.nameIndex[try vm.toJavaString(vm.aR(a, 0))] ?? 0)
        }
        n(KE, "nativeNextId()I") { vm, _ in RealInputIds.next &+= 1; vm.ret(RealInputIds.next) }
    }
}
enum RealInputIds { nonisolated(unsafe) static var next: Int32 = 0x1000 }
