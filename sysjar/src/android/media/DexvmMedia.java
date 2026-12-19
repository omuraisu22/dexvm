package android.media;

import android.os.PersistableBundle;
import android.view.Surface;

import java.lang.reflect.Method;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.Map;

/**
 * 本物の android.media（MediaCodec・MediaCodecList・AudioTrack）の native の中身（本物では libmedia_jni と
 * MediaCodec/Codec2・AudioFlinger）。変換と音はページの media.js（WebCodecs・Web Audio）に頼む。
 * dexvm.sys.jni.android_media_* から呼ばれる。package-private のコンストラクタを使うので android.media に置く。
 */
public final class DexvmMedia {
    // media.js の DexMediaHost.call と同じ番号
    static final int OP_CREATE = 1, OP_CONFIGURE = 2, OP_INPUT = 3, OP_PEEK = 4, OP_TAKE = 5, OP_RENDER = 6,
        OP_FLUSH = 7, OP_RELEASE = 8, OP_PENDING = 9, OP_SURFACE = 10, OP_CAN = 11,
        OP_WAIT = 12, OP_KICK = 13,   // 12・13 はスレッドありの版だけ（Worker の中で答える。ページまで行かない）
        OP_NEXT = 14;   // 見出しと中身を 1 回で取る（入れ物に入りきれば取ってしまう。返すのは 1 = 取った・0 = 大きすぎて残した・-1 = 無い）
    static final int AT_CREATE = 20, AT_WRITE = 21, AT_PLAY = 22, AT_PAUSE = 23, AT_FLUSH = 24, AT_RELEASE = 25,
        AT_POSITION = 26, AT_VOLUME = 27;

    static int host(int op, int id, byte[] b, int off, int len, long a, int x) {
        return dexvm.sys.Sys.media(op, id, b, off, len, a, x);
    }
    static byte[] utf8(String s) {
        try { return s.getBytes("UTF-8"); } catch (Exception e) { return s.getBytes(); }
    }

    // ================= MediaCodecList =================

    /** 候補（mime, 名前）。ページが変換できるものだけを並べる */
    static final String[][] CANDIDATES = {
        { "video/avc", "c2.dexvm.avc.decoder" },
        { "video/hevc", "c2.dexvm.hevc.decoder" },
        { "video/x-vnd.on2.vp9", "c2.dexvm.vp9.decoder" },
        { "video/x-vnd.on2.vp8", "c2.dexvm.vp8.decoder" },
        { "video/av01", "c2.dexvm.av1.decoder" },
        { "audio/mp4a-latm", "c2.dexvm.aac.decoder" },
        { "audio/opus", "c2.dexvm.opus.decoder" },
        { "audio/vorbis", "c2.dexvm.vorbis.decoder" },
        { "audio/mpeg", "c2.dexvm.mp3.decoder" },
        { "audio/flac", "c2.dexvm.flac.decoder" },
    };
    private static String[] listNames, listMimes;

    static synchronized void initList() {
        if (listNames != null) return;
        ArrayList<String> n = new ArrayList<>(), m = new ArrayList<>();
        for (String[] c : CANDIDATES) {
            byte[] b = utf8(c[0]);
            if (host(OP_CAN, 0, b, 0, b.length, 0, 0) == 1) { m.add(c[0]); n.add(c[1]); }
        }
        listNames = n.toArray(new String[0]);
        listMimes = m.toArray(new String[0]);
    }
    public static int codecCount() { initList(); return listNames.length; }
    public static String codecName(int i) { initList(); check(i); return listNames[i]; }
    public static String[] supportedTypes(int i) { initList(); check(i); return new String[] { listMimes[i] }; }
    public static int attributes(int i) {
        // kFlagIsVendor(2) | kFlagIsHardwareAccelerated(8)（ブラウザの変換器は端末の GPU・専用の部品を使う）
        return 2 | 8;
    }
    public static int findByName(String name) {
        initList();
        for (int i = 0; i < listNames.length; i++) if (listNames[i].equals(name)) return i;
        return -1;
    }
    static int findByType(String mime) {
        initList();
        for (int i = 0; i < listMimes.length; i++) if (listMimes[i].equalsIgnoreCase(mime)) return i;
        return -1;
    }
    private static void check(int i) {
        if (i < 0 || i >= listNames.length) throw new IllegalArgumentException("index " + i);
    }

    public static MediaCodecInfo.CodecCapabilities capabilities(int i, String type) {
        initList(); check(i);
        String mime = listMimes[i];
        boolean video = mime.startsWith("video/");
        Map<String, Object> def = new HashMap<>();
        def.put(MediaFormat.KEY_MIME, mime);
        Map<String, Object> caps = new HashMap<>();
        int[] colors;
        if (video) {
            caps.put("size-range", "2x2-4096x4096");
            caps.put("alignment", "2x2");
            caps.put("block-size", "16x16");
            caps.put("block-count-range", "1-65536");
            caps.put("blocks-per-second-range", "1-3932160");
            caps.put("frame-rate-range", "1-240");
            caps.put("bitrate-range", "1-240000000");
            caps.put("feature-adaptive-playback", 1);   // 本物も機能は数（Int32）
            colors = new int[] { MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface };
        } else {
            caps.put("sample-rate-ranges", "7350-192000");
            caps.put("max-channel-count", "8");
            caps.put("bitrate-range", "1-10000000");
            colors = new int[0];
        }
        MediaCodecInfo.CodecProfileLevel[] pl = profileLevels(mime);
        // 本物は CodecCapsLegacyImpl implements CodecCapsIntf（型合わせの jar には implements が無いので Object を通す）
        Object impl = new MediaCodecInfo.CodecCapabilities.CodecCapsLegacyImpl(pl, colors, false, def, caps);
        return new MediaCodecInfo.CodecCapabilities((MediaCodecInfo.CodecCapabilities.CodecCapsIntf) impl);
    }
    private static MediaCodecInfo.CodecProfileLevel pl(int p, int l) {
        MediaCodecInfo.CodecProfileLevel x = new MediaCodecInfo.CodecProfileLevel();
        x.profile = p; x.level = l; return x;
    }
    /** ブラウザが変換できる、ふつうの形（高い方のレベルまで） */
    private static MediaCodecInfo.CodecProfileLevel[] profileLevels(String mime) {
        switch (mime) {
            case "video/avc": return new MediaCodecInfo.CodecProfileLevel[] {
                pl(0x01, 0x8000), pl(0x10000, 0x8000), pl(0x02, 0x8000), pl(0x08, 0x8000), pl(0x80000, 0x8000) };   // Baseline・ConstrainedBaseline・Main・High・ConstrainedHigh @5.1
            case "video/hevc": return new MediaCodecInfo.CodecProfileLevel[] { pl(0x01, 0x10000), pl(0x02, 0x10000) };   // Main・Main10 @Main 5.1
            case "video/x-vnd.on2.vp9": return new MediaCodecInfo.CodecProfileLevel[] { pl(0x01, 0x200), pl(0x04, 0x200) };   // Profile0・Profile2 @5.1
            case "video/x-vnd.on2.vp8": return new MediaCodecInfo.CodecProfileLevel[] { pl(0x01, 0x01) };
            case "video/av01": return new MediaCodecInfo.CodecProfileLevel[] { pl(0x01, 0x2000), pl(0x02, 0x2000) };   // Main8・Main10 @5.1
            case "audio/mp4a-latm": return new MediaCodecInfo.CodecProfileLevel[] { pl(2, 0), pl(5, 0), pl(29, 0) };   // LC・HE・HEv2
            default: return new MediaCodecInfo.CodecProfileLevel[0];
        }
    }
    public static Map<String, Object> globalSettings() { return new HashMap<>(); }

    static MediaCodecInfo infoByName(String name) {
        for (MediaCodecInfo i : new MediaCodecList(MediaCodecList.ALL_CODECS).getCodecInfos())
            if (i.getName().equals(name)) return i;
        return null;
    }

    // ================= MediaCodec =================

    private static final IdentityHashMap<MediaCodec, Codec> codecs = new IdentityHashMap<>();
    static Codec codec(MediaCodec mc) {
        Codec c;
        synchronized (codecs) { c = codecs.get(mc); }
        if (c == null) throw new IllegalStateException("DexVM: codec is released");
        return c;
    }

    public static void setup(MediaCodec mc, String name, boolean nameIsType, boolean encoder) throws java.io.IOException {
        if (encoder) throw new java.io.IOException("DexVM: encoders are not available");
        int i = nameIsType ? findByType(name) : findByName(name);
        if (i < 0) {
            if (nameIsType) throw new IllegalArgumentException("Failed to initialize " + name + ", error 0xfffffffe");
            throw new IllegalArgumentException("Failed to initialize " + name + ", error 0xfffffffe");
        }
        Codec c = new Codec(mc, listNames[i], listMimes[i]);
        synchronized (codecs) { codecs.put(mc, c); }
    }

    static final class Codec {
        static final int NIN = 8, NOUT = 16;
        final MediaCodec mc;
        final String name, mime;
        final boolean video;
        int id;
        boolean async, started, paused, eosQueued, frameListener;
        Map<String, Object> inFormat = new HashMap<>(), outFormat = new HashMap<>();
        int layer;
        // 本物の入れ物は native のメモリ（DirectByteBuffer。MediaCodec の Java が DirectByteBuffer として扱う）
        final ByteBuffer[] inBufs = new ByteBuffer[NIN];
        int inSize = 128 * 1024;
        /** i 番の入力の入れ物（無ければ作る） */
        ByteBuffer inBuf(int i) {
            ByteBuffer b = inBufs[i];
            if (b == null) inBufs[i] = b = ByteBuffer.allocateDirect(inSize).order(ByteOrder.nativeOrder());
            return b;
        }
        final boolean[] inApp = new boolean[NIN];        // アプリが持っている（dequeue して、まだ queue していない）
        final ByteBuffer[] outBufs = new ByteBuffer[NOUT];
        final int[] outTag = new int[NOUT];
        final long[] outTime = new long[NOUT];
        final boolean[] outUsed = new boolean[NOUT];
        final byte[] head = new byte[24];
        final byte[] nbuf = new byte[24 + 32768];   // OP_NEXT 用: 見出し 24 バイトのあとに中身

        Codec(MediaCodec mc, String name, String mime) {
            this.mc = mc; this.name = name; this.mime = mime; this.video = mime.startsWith("video/");
        }

        synchronized void configure(String[] keys, Object[] values, Surface surface, int flags) {
            if ((flags & 1) != 0) throw new IllegalArgumentException("DexVM: encoders are not available");
            inFormat = new HashMap<>();
            if (keys != null) for (int k = 0; k < keys.length; k++) inFormat.put(keys[k], values[k]);
            if (!inFormat.containsKey(MediaFormat.KEY_MIME)) inFormat.put(MediaFormat.KEY_MIME, mime);
            if (id == 0) {
                byte[] m = utf8(mime);
                id = host(OP_CREATE, 0, m, 0, m.length, 0, 0);
                if (id <= 0) { id = 0; throw new MediaCodec.CodecException(-12, 0, "DexVM: this browser cannot decode " + mime); }
            }
            layer = surface == null ? 0 : dexvm.sys.Sys.surfaceLayer(surface);
            byte[] t = utf8(text(inFormat));
            if (host(OP_CONFIGURE, id, t, 0, t.length, 0, layer) < 0)
                throw new MediaCodec.CodecException(-22, 0, "DexVM: configure failed for " + mime);
            outFormat = new HashMap<>();
            if (video) {
                outFormat.put(MediaFormat.KEY_MIME, "video/raw");
                outFormat.put(MediaFormat.KEY_WIDTH, intOf(inFormat.get(MediaFormat.KEY_WIDTH), 0));
                outFormat.put(MediaFormat.KEY_HEIGHT, intOf(inFormat.get(MediaFormat.KEY_HEIGHT), 0));
                outFormat.put(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface);
            } else {
                outFormat.put(MediaFormat.KEY_MIME, "audio/raw");
                outFormat.put(MediaFormat.KEY_SAMPLE_RATE, intOf(inFormat.get(MediaFormat.KEY_SAMPLE_RATE), 48000));
                outFormat.put(MediaFormat.KEY_CHANNEL_COUNT, intOf(inFormat.get(MediaFormat.KEY_CHANNEL_COUNT), 2));
                outFormat.put(MediaFormat.KEY_PCM_ENCODING, AudioFormat.ENCODING_PCM_16BIT);
            }
            // 入れ物の大きさ: アプリ（ExoPlayer など）が KEY_MAX_INPUT_SIZE で言った大きさ。言わない時だけ大きめ。
            // 前は動画で 2MB より小さくしなかったので、8 個で 16MB 使っていた（720p の H.264 なら 1 個 0.7MB で足りる）
            int size = intOf(inFormat.get(MediaFormat.KEY_MAX_INPUT_SIZE), 0);
            if (size <= 0) size = video ? 2 * 1024 * 1024 : 128 * 1024;
            size = Math.max(size, 4096);
            inSize = size;
            for (int i = 0; i < NIN; i++) {
                // 使う時に作る（小さすぎる・大きすぎる古い入れ物は捨てる）
                if (inBufs[i] != null && (inBufs[i].capacity() < size || inBufs[i].capacity() > size * 2)) inBufs[i] = null;
                inApp[i] = false;
            }
            resetOut();
        }
        void resetOut() { for (int i = 0; i < NOUT; i++) outUsed[i] = false; }

        synchronized void start() {
            if (id == 0) throw new IllegalStateException("not configured");
            started = true; paused = false;
            if (async) Pump.wake();
        }
        synchronized void stop() {
            started = false;
            if (id != 0) host(OP_FLUSH, id, null, 0, 0, 0, 0);
            for (int i = 0; i < NIN; i++) inApp[i] = false;
            resetOut();
            eosQueued = false;
        }
        synchronized void flush() {
            if (id != 0) host(OP_FLUSH, id, null, 0, 0, 0, 0);
            for (int i = 0; i < NIN; i++) inApp[i] = false;
            resetOut();
            eosQueued = false;
            // 本物: 呼び返しのやりかたでは flush のあと start() を呼ぶまで止まっている
            if (async) paused = true;
        }
        synchronized void release() {
            started = false;
            if (id != 0) host(OP_RELEASE, id, null, 0, 0, 0, 0);
            id = 0;
        }
        void reset() { release(); eosQueued = false; }

        // ---- 入力 ----
        synchronized int dequeueInput() {
            if (!started || eosQueued || id == 0) return MediaCodec.INFO_TRY_AGAIN_LATER;
            if (busy()) return MediaCodec.INFO_TRY_AGAIN_LATER;
            for (int i = 0; i < NIN; i++) if (!inApp[i]) { inApp[i] = true; inBuf(i).clear(); return i; }
            return MediaCodec.INFO_TRY_AGAIN_LATER;
        }
        boolean busy() { return host(OP_PENDING, id, null, 0, 0, 0, 0) >= limit(); }
        int limit() { return video ? 6 : 24; }
        int lastPending = -1;
        synchronized ByteBuffer buffer(boolean input, int i) {
            if (input) {
                if (i < 0 || i >= NIN || !inApp[i]) return null;
                // 本物の JNI（NewDirectByteBuffer）と同じく、呼ぶたびに同じ中身を指す新しい ByteBuffer を返す
                // （MediaCodec は queue/release のときに返した ByteBuffer を free する）
                // duplicate() は free を元と分け合うので、番地から別の DirectByteBuffer を作る
                return view(inBufs[i], 0, inBufs[i].capacity());
            }
            if (i < 0 || i >= NOUT || !outUsed[i] || outBufs[i] == null) return null;
            ByteBuffer o = outBufs[i];
            ByteBuffer v = view(o, 0, o.capacity());
            v.limit(o.limit()); v.position(o.position());
            return v;
        }
        // JNI の NewDirectByteBuffer(番地, 大きさ) と同じ: 同じ C のメモリを指す、free が別の ByteBuffer
        static ByteBuffer view(ByteBuffer base, int off, int cap) {
            try {
                if (sAddr == null) {
                    Class<?> c = Class.forName("java.nio.DirectByteBuffer");
                    sAddr = c.getMethod("address");
                    sCtor = c.getDeclaredConstructor(long.class, int.class);
                    sCtor.setAccessible(true);
                }
                long a = (Long) sAddr.invoke(base);
                ByteBuffer b = (ByteBuffer) sCtor.newInstance(a + off, cap);
                return b.order(ByteOrder.nativeOrder());
            } catch (Exception e) {
                throw new IllegalStateException("DexVM: direct buffer view", e);
            }
        }
        static java.lang.reflect.Method sAddr;
        static java.lang.reflect.Constructor<?> sCtor;
        void queueInput(int i, int offset, int size, long timeUs, int flags) {
            byte[] arr;
            synchronized (this) {
                if (i < 0 || i >= NIN || !inApp[i]) throw new IllegalStateException("bad input index " + i);
                arr = new byte[Math.max(0, size)];
                ByteBuffer d = inBufs[i].duplicate();
                d.clear(); d.position(offset); d.get(arr, 0, size);
                offset = 0;
                inApp[i] = false;
                if ((flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) eosQueued = true;
            }
            int r = host(OP_INPUT, id, arr, offset, size, timeUs, flags);
            if (r < 0) {
                // 本物と同じく、失敗したら「エラーの状態」: もう知らせを送らない（stop・reset・release を待つ）
                synchronized (this) { started = false; }
                throw new MediaCodec.CodecException(-1, 0, "DexVM: decode failed (" + mime + ")");
            }
            if (async) Pump.wake();
        }

        // ---- 出力 ----
        static final int NONE = Integer.MIN_VALUE;
        /** 出力を 1 つ取る。返すのは 入れ物の番号・INFO_OUTPUT_FORMAT_CHANGED（-2）・NONE（無い）。失敗は例外 */
        synchronized int takeOutput(MediaCodec.BufferInfo info) {
            if (!started || paused || id == 0) return NONE;
            boolean free = false;
            for (int k = 0; k < NOUT; k++) if (!outUsed[k]) { free = true; break; }
            // 入れ物が全部アプリの手元にある間は、ページに聞かない（返された時に releaseOutput が係を起こす）。
            // iPad の記録では、これが 1 秒に 170 回ほどの空振りの「出来たか」だった
            if (!free) return NONE;
            // 見出しと中身を 1 回の頼みで取る（ページへの往復を減らす）
            byte[] hb = nbuf;
            int pr = host(OP_NEXT, id, hb, 0, hb.length, 0, 0);
            ByteBuffer h = ByteBuffer.wrap(hb, 0, 24).order(ByteOrder.LITTLE_ENDIAN);
            lastPending = h.getInt(20);   // ページは「待っている数」も一緒に書く（OP_PENDING をもう一度呼ばずに済む）
            if (pr < 0) return NONE;
            boolean got = free && pr == 1;
            int kind = h.getInt(0), size = h.getInt(4);
            long timeUs = (long) h.getDouble(8);
            int tag = h.getInt(16);
            if (kind == 0 || kind == 2) {
                int slot = -1;
                for (int k = 0; k < NOUT; k++) if (!outUsed[k]) { slot = k; break; }
                if (slot < 0) return NONE;   // 返されていない入れ物が多すぎる
                ByteBuffer ob = outBufs[slot] != null && outBufs[slot].capacity() >= size ? outBufs[slot] : ByteBuffer.allocateDirect(Math.max(size, 1)).order(ByteOrder.nativeOrder());
                ob.clear();
                if (got) ob.put(nbuf, 24, size);
                else { byte[] d = new byte[size]; host(OP_TAKE, id, d, 0, size, 0, 0); ob.put(d, 0, size); }
                ob.flip();
                outUsed[slot] = true; outTag[slot] = tag; outTime[slot] = timeUs;
                outBufs[slot] = ob;
                if (kind == 2) info.set(0, 0, timeUs, MediaCodec.BUFFER_FLAG_END_OF_STREAM);
                else info.set(0, size, timeUs, 0);
                return slot;
            }
            byte[] d = new byte[size];
            if (got) System.arraycopy(nbuf, 24, d, 0, size);
            else host(OP_TAKE, id, d, 0, size, 0, 0);
            String text;
            try { text = new String(d, "UTF-8"); } catch (Exception e) { text = new String(d); }
            if (kind == 1) {
                for (String line : text.split("\n")) {
                    int e = line.indexOf('=');
                    if (e <= 0) continue;
                    String k = line.substring(0, e), v = line.substring(e + 1).trim();
                    try { outFormat.put(k, Integer.parseInt(v)); } catch (NumberFormatException x) { outFormat.put(k, v); }
                }
                return MediaCodec.INFO_OUTPUT_FORMAT_CHANGED;
            }
            throw new MediaCodec.CodecException(-1, 0, "DexVM: " + text);
        }
        int dequeueOutput(MediaCodec.BufferInfo info) {
            int r = takeOutput(info);
            return r == NONE ? MediaCodec.INFO_TRY_AGAIN_LATER : r;
        }
        void releaseOutput(int i, boolean render, long timeNs) {
            int tag;
            long t;
            synchronized (this) {
                if (i < 0 || i >= NOUT || !outUsed[i]) throw new IllegalStateException("bad output index " + i);
                outUsed[i] = false;
                tag = outTag[i]; t = outTime[i];
                if (id == 0) return;
            }
            // 出す時刻（System.nanoTime の時計）も渡す: ページはその時刻の画面の更新で出す（早く出しすぎない）
            if (video) host(OP_RENDER, id, null, 0, 0, render ? (timeNs > 0 ? timeNs : 1) : 0, tag);
            if (render && video && frameListener) {
                // 本物: EVENT_FRAME_RENDERED（obj は mediaTimeUs と systemNano の組の Map）
                HashMap<String, Object> m = new HashMap<>();
                m.put("0-media-time-us", t);
                m.put("0-system-nano", System.nanoTime());
                post(3, 0, 0, m);
            }
            if (async) Pump.wake();
        }
        synchronized void setSurface(Surface s) {
            layer = s == null ? 0 : dexvm.sys.Sys.surfaceLayer(s);
            if (id != 0) host(OP_SURFACE, id, null, 0, 0, 0, layer);
        }

        // ---- 呼び返しのやりかた（本物の MediaCodec の EventHandler に postEventFromNative で知らせる） ----
        private static Method postMethod;
        void post(int what, int arg1, int arg2, Object obj) {
            try {
                if (postMethod == null) {
                    Method m = MediaCodec.class.getDeclaredMethod("postEventFromNative", int.class, int.class, int.class, Object.class);
                    m.setAccessible(true);
                    postMethod = m;
                }
                postMethod.invoke(mc, what, arg1, arg2, obj);
            } catch (Exception e) {
                android.util.Log.e("DexvmMedia", "postEventFromNative", e);
            }
        }
        /** 空いた入れ物・出来たものを知らせる（Pump のスレッドから。何か知らせたら true） */
        boolean pump() {
            boolean did = false;
            ArrayList<Integer> inputs = new ArrayList<>();
            ArrayList<Object[]> events = new ArrayList<>();
            synchronized (this) {
                if (!started || paused || id == 0) return false;
                lastPending = -1;
                // 先に出来たものを取る（取り終えたあとの「待っている数」で入れ物を出すか決める）
                for (int n = 0; n < NOUT; n++) {
                    MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
                    int r;
                    try { r = takeOutput(info); }
                    catch (MediaCodec.CodecException e) { events.add(new Object[] { 3, 0, e }); started = false; break; }
                    if (r == NONE) break;
                    if (r == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) events.add(new Object[] { 4, 0, new HashMap<>(outFormat) });
                    else events.add(new Object[] { 2, r, info });
                }
                if (started && !eosQueued && (lastPending >= 0 ? lastPending < limit() : !busy())) {
                    // 一度に渡すのは、変換器が受け付ける数（limit）まで（全部渡すと入れ物を全部作ることになる）
                    int held = 0;
                    for (int i = 0; i < NIN; i++) if (inApp[i]) held++;
                    for (int i = 0; i < NIN && held < limit(); i++) if (!inApp[i]) { inApp[i] = true; inBuf(i).clear(); inputs.add(i); held++; }
                }
            }
            // 知らせは鍵（synchronized）の外で（受け手がすぐ queue・release するので）
            for (int i : inputs) { post(1, 1, i, null); did = true; }
            for (Object[] e : events) { post(1, (Integer) e[0], (Integer) e[1], e[2]); did = true; }
            return did;
        }
    }

    /** 呼び返しのやりかたの変換器を見て回るスレッド（本物の MediaCodec の looper の代わり） */
    static final class Pump implements Runnable {
        private static Thread thread;
        private static final Object lock = new Object();
        private static boolean kicked;
        static void wake() {
            synchronized (lock) {
                kicked = true;
                if (thread == null) {
                    thread = new Thread(new Pump(), "DexVM-MediaCodec");
                    thread.setDaemon(true);
                    thread.start();
                } else lock.notifyAll();
            }
            // スレッドありの版: Pump は Worker の中で「ページから知らせが来るまで」寝ているので、そちらも起こす
            host(OP_KICK, 0, null, 0, 0, 0, 0);
        }
        public void run() {
            // ページの知らせの番号（出来たもの・空いた入れ物があると増える）。無い版（-1）は前と同じく少しずつ見て回る
            int gen = host(OP_WAIT, 0, null, 0, 0, -1, 0);
            boolean events = gen >= 0;
            long lastActive = System.nanoTime();
            while (true) {
                int seen = gen;
                ArrayList<Codec> list;
                synchronized (codecs) { list = new ArrayList<>(codecs.values()); }
                boolean any = false, did = false;
                for (Codec c : list) {
                    if (!c.async) continue;
                    if (c.started && !c.paused && c.id != 0) any = true;
                    try { if (c.pump()) did = true; } catch (Throwable t) { android.util.Log.e("DexvmMedia", "pump", t); }
                }
                long now = System.nanoTime();
                synchronized (lock) {
                    if (any || kicked) lastActive = now;
                    else if (now - lastActive > 3_000_000_000L) { thread = null; return; }   // 3 秒ほど何も無ければ終わる
                    kicked = false;
                    if (!events) {
                        try { lock.wait(did ? 1 : 5); } catch (InterruptedException e) { thread = null; return; }
                        continue;
                    }
                }
                if (did) { gen = host(OP_WAIT, 0, null, 0, 0, -1, 0); continue; }   // 知らせたので、すぐもう一度見る
                // 何も無い: 知らせが来るまで寝る（念のため、動いている時は 20ms・何も無い時は 200ms で一度見る）
                gen = host(OP_WAIT, 0, null, 0, 0, seen, any ? 20 : 200);
                if (gen < 0) { events = false; gen = 0; }
            }
        }
    }

    public static void setCallback(MediaCodec mc, Object cb) { Codec c = codec(mc); c.async = cb != null; if (c.async && c.started) Pump.wake(); }
    public static void configure(MediaCodec mc, String[] keys, Object[] values, Surface s, int flags) { codec(mc).configure(keys, values, s, flags); }
    public static void start(MediaCodec mc) { codec(mc).start(); }
    public static void stop(MediaCodec mc) { codec(mc).stop(); }
    public static void flush(MediaCodec mc) { codec(mc).flush(); }
    public static void reset(MediaCodec mc) { codec(mc).reset(); }
    public static void release(MediaCodec mc) {
        Codec c;
        synchronized (codecs) { c = codecs.remove(mc); }
        if (c != null) c.release();
    }
    public static int dequeueInput(MediaCodec mc, long timeoutUs) {
        Codec c = codec(mc);
        long until = System.nanoTime() + Math.max(0, timeoutUs) * 1000;
        while (true) {
            int r = c.dequeueInput();
            if (r >= 0 || timeoutUs == 0 || (timeoutUs > 0 && System.nanoTime() >= until)) return r;
            try { Thread.sleep(2); } catch (InterruptedException e) { return r; }
        }
    }
    public static void queueInput(MediaCodec mc, int i, int off, int size, long timeUs, int flags) { codec(mc).queueInput(i, off, size, timeUs, flags); }
    public static void queueSecureInput(MediaCodec mc, int i, int off, MediaCodec.CryptoInfo info, long timeUs, int flags) {
        int size = 0;
        if (info != null) {
            for (int k = 0; k < info.numSubSamples; k++) {
                if (info.numBytesOfClearData != null) size += info.numBytesOfClearData[k];
                if (info.numBytesOfEncryptedData != null) size += info.numBytesOfEncryptedData[k];
            }
            if (info.mode != MediaCodec.CRYPTO_MODE_UNENCRYPTED)
                throw new MediaCodec.CryptoException(MediaCodec.CryptoException.ERROR_UNSUPPORTED_OPERATION, "DexVM: encrypted media is not supported");
        }
        codec(mc).queueInput(i, off, size, timeUs, flags);
    }
    public static int dequeueOutput(MediaCodec mc, MediaCodec.BufferInfo info, long timeoutUs) {
        Codec c = codec(mc);
        long until = System.nanoTime() + Math.max(0, timeoutUs) * 1000;
        while (true) {
            int r = c.dequeueOutput(info);
            if (r != MediaCodec.INFO_TRY_AGAIN_LATER || timeoutUs == 0 || (timeoutUs > 0 && System.nanoTime() >= until)) return r;
            try { Thread.sleep(2); } catch (InterruptedException e) { return r; }
        }
    }
    public static void releaseOutput(MediaCodec mc, int i, boolean render, long timeNs) { codec(mc).releaseOutput(i, render, timeNs); }
    public static ByteBuffer buffer(MediaCodec mc, boolean input, int i) { return codec(mc).buffer(input, i); }
    public static Map<String, Object> format(MediaCodec mc, boolean input) {
        Codec c = codec(mc);
        synchronized (c) { return new HashMap<>(input ? c.inFormat : c.outFormat); }
    }
    public static void setSurface(MediaCodec mc, Surface s) { codec(mc).setSurface(s); }
    public static void enableFrameRendered(MediaCodec mc, boolean on) { codec(mc).frameListener = on; }
    public static String canonicalName(MediaCodec mc) { return codec(mc).name; }
    public static MediaCodecInfo ownInfo(MediaCodec mc) { return infoByName(codec(mc).name); }
    public static PersistableBundle metrics() { return new PersistableBundle(); }

    /** MediaFormat の値 → media.js が読む「キー=値」の行（ByteBuffer は 16 進） */
    static String text(Map<String, Object> f) {
        StringBuilder sb = new StringBuilder();
        for (Map.Entry<String, Object> e : f.entrySet()) {
            Object v = e.getValue();
            sb.append(e.getKey()).append('=');
            if (v instanceof ByteBuffer) {
                ByteBuffer b = ((ByteBuffer) v).duplicate();
                b.position(0);
                while (b.hasRemaining()) {
                    int x = b.get() & 255;
                    sb.append(Character.forDigit(x >> 4, 16)).append(Character.forDigit(x & 15, 16));
                }
            } else sb.append(v);
            sb.append('\n');
        }
        return sb.toString();
    }
    static int intOf(Object o, int def) {
        if (o instanceof Number) return ((Number) o).intValue();
        if (o instanceof String) try { return Integer.parseInt((String) o); } catch (NumberFormatException e) {}
        return def;
    }

    // ================= AudioTrack =================

    static final class Track {
        int id, rate, ch, encoding, bufBytes;
        long written;
        boolean playing;
    }
    private static final IdentityHashMap<AudioTrack, Track> tracks = new IdentityHashMap<>();
    private static int nextSession = 1;
    static Track track(AudioTrack t) {
        synchronized (tracks) { return tracks.get(t); }
    }

    public static int trackSetup(AudioTrack at, int[] sampleRate, AudioFormat.ChannelMasks masks, int encoding, int bufBytes, int mode, int[] session) {
        int rate = sampleRate != null && sampleRate.length > 0 && sampleRate[0] > 0 ? sampleRate[0] : 48000;
        if (sampleRate != null && sampleRate.length > 0) sampleRate[0] = rate;
        int ch = masks != null ? masks.getChannelCount() : 2;
        if (ch <= 0) ch = 2;
        if (encoding != AudioFormat.ENCODING_PCM_16BIT && encoding != AudioFormat.ENCODING_PCM_FLOAT
            && encoding != AudioFormat.ENCODING_PCM_8BIT && encoding != AudioFormat.ENCODING_DEFAULT) return -2;   // ERROR_BAD_VALUE
        int id = host(AT_CREATE, 0, null, 0, 0, rate, ch);
        if (id <= 0) return -1;   // ERROR（音が出せないページ）
        Track t = new Track();
        t.id = id; t.rate = rate; t.ch = ch; t.encoding = encoding; t.bufBytes = bufBytes;
        synchronized (tracks) { tracks.put(at, t); }
        if (session != null && session.length > 0 && session[0] == 0) session[0] = newSession();
        at.mNativeTrackInJavaObj = id;
        return 0;
    }
    public static synchronized int newSession() { return ++nextSession * 8 + 1; }
    public static int minBufferSize(int rate, int ch, int encoding) {
        int bytes = encoding == AudioFormat.ENCODING_PCM_FLOAT ? 4 : encoding == AudioFormat.ENCODING_PCM_8BIT ? 1 : 2;
        return Math.max(1024, rate / 10 * ch * bytes);   // 100ms
    }
    public static void trackStart(AudioTrack at) { Track t = track(at); if (t != null) { t.playing = true; host(AT_PLAY, t.id, null, 0, 0, 0, 0); } }
    public static void trackPause(AudioTrack at) { Track t = track(at); if (t != null) { t.playing = false; host(AT_PAUSE, t.id, null, 0, 0, 0, 0); } }
    /** stop: 本物は「ためた分を鳴らし終えてから止まる」。鳴らし続けて、位置だけ進む */
    public static void trackStop(AudioTrack at) { }
    public static void trackFlush(AudioTrack at) { Track t = track(at); if (t != null) { t.written = 0; host(AT_FLUSH, t.id, null, 0, 0, 0, 0); } }
    public static void trackRelease(AudioTrack at) {
        Track t;
        synchronized (tracks) { t = tracks.remove(at); }
        if (t != null) host(AT_RELEASE, t.id, null, 0, 0, 0, 0);
    }
    public static int trackPosition(AudioTrack at) { Track t = track(at); return t == null ? 0 : host(AT_POSITION, t.id, null, 0, 0, 0, 0); }
    public static int trackTimestamp(AudioTrack at, long[] out) {
        Track t = track(at);
        if (t == null || !t.playing) return -1;
        // ページは「鳴った位置」と「それが耳に届いた時刻」（System.nanoTime の時計の ns）を組で返す
        byte[] tb = new byte[8];
        int pos = host(AT_POSITION, t.id, tb, 0, 8, 1, 0);
        if (pos <= 0) return -1;
        long ns = ByteBuffer.wrap(tb).order(ByteOrder.LITTLE_ENDIAN).getLong(0);
        out[0] = pos; out[1] = ns > 0 ? ns : System.nanoTime();
        return 0;
    }
    public static void trackVolume(AudioTrack at, float l, float r) { Track t = track(at); if (t != null) host(AT_VOLUME, t.id, null, 0, 0, Math.round(Math.max(l, r) * 1000), 0); }
    public static int trackRate(AudioTrack at) { Track t = track(at); return t == null ? 48000 : t.rate; }
    public static int trackBufferFrames(AudioTrack at) {
        Track t = track(at);
        if (t == null) return 0;
        int fb = t.ch * (t.encoding == AudioFormat.ENCODING_PCM_FLOAT ? 4 : t.encoding == AudioFormat.ENCODING_PCM_8BIT ? 1 : 2);
        return Math.max(1, t.bufBytes / fb);
    }
    public static int trackLatency(AudioTrack at) {
        Track t = track(at);
        return t == null ? 0 : (int) (1000L * trackBufferFrames(at) / Math.max(1, t.rate)) + 20;
    }

    /** PCM を書く（16 ビットに直してページへ）。blocking なら全部書けるまで待つ */
    public static int trackWrite(AudioTrack at, byte[] data, int off, int size, int format, boolean blocking) {
        Track t = track(at);
        if (t == null) return -3;   // ERROR_INVALID_OPERATION
        byte[] pcm = data; int po = off, pn = size;
        if (format == AudioFormat.ENCODING_PCM_8BIT) {
            pcm = new byte[size * 2]; po = 0; pn = size * 2;
            for (int i = 0; i < size; i++) { int v = ((data[off + i] & 255) - 128) << 8; pcm[2 * i] = (byte) v; pcm[2 * i + 1] = (byte) (v >> 8); }
        }
        int done = 0;
        while (true) {
            int r = host(AT_WRITE, t.id, pcm, po + done, pn - done, 0, 0);
            if (r < 0) return done > 0 ? scaleBack(done, format) : -1;
            done += r;
            if (done >= pn || !blocking) break;
            try { Thread.sleep(10); } catch (InterruptedException e) { break; }
        }
        t.written += done;
        return scaleBack(done, format);
    }
    private static int scaleBack(int bytes16, int format) { return format == AudioFormat.ENCODING_PCM_8BIT ? bytes16 / 2 : bytes16; }
    public static int trackWriteBuffer(AudioTrack at, ByteBuffer buf, int pos, int size, int format, boolean blocking) {
        if (format == AudioFormat.ENCODING_PCM_FLOAT) {
            ByteBuffer d = buf.duplicate().order(ByteOrder.nativeOrder());
            d.position(pos);
            float[] f = new float[size / 4];
            d.asFloatBuffer().get(f);
            int r = trackWriteFloat(at, f, 0, f.length, blocking);
            return r < 0 ? r : r * 4;
        }
        byte[] b = new byte[size];
        ByteBuffer d = buf.duplicate();
        d.position(pos);
        d.get(b, 0, size);
        return trackWrite(at, b, 0, size, format, blocking);
    }
    public static int trackWriteShort(AudioTrack at, short[] data, int off, int size, boolean blocking) {
        byte[] b = new byte[size * 2];
        for (int i = 0; i < size; i++) { short v = data[off + i]; b[2 * i] = (byte) v; b[2 * i + 1] = (byte) (v >> 8); }
        int r = trackWrite(at, b, 0, b.length, AudioFormat.ENCODING_PCM_16BIT, blocking);
        return r < 0 ? r : r / 2;
    }
    public static int trackWriteFloat(AudioTrack at, float[] data, int off, int size, boolean blocking) {
        byte[] b = new byte[size * 2];
        for (int i = 0; i < size; i++) {
            float x = Math.max(-1f, Math.min(1f, data[off + i]));
            int v = x < 0 ? (int) (x * 32768) : (int) (x * 32767);
            b[2 * i] = (byte) v; b[2 * i + 1] = (byte) (v >> 8);
        }
        int r = trackWrite(at, b, 0, b.length, AudioFormat.ENCODING_PCM_16BIT, blocking);
        return r < 0 ? r : r / 2;
    }
}
