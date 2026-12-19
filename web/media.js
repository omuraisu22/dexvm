// 動画・音: Java の android.media.MediaCodec・AudioTrack（framework の、本物と同じ働きの部品）から頼まれて、
// ページの WebCodecs（VideoDecoder・AudioDecoder）で中身を戻し、絵は Surface の部品の <canvas> に、音は Web Audio で出す。
// Swift → JS は同期の呼び出し（dexvm.media）。WebCodecs の結果はあとで届くので、ためておいて Java が取りに来る（dequeueOutputBuffer）。

class DexCodec {
  constructor(host, id, mime) {
    this.host = host; this.id = id; this.mime = mime;
    this.video = mime.startsWith('video/');
    this.out = [];           // { kind: 0 データ / 1 形式 / 2 終わり / 3 失敗, data, timeUs, tag }
    this.frames = new Map(); // tag → VideoFrame（Java が releaseOutputBuffer するまで持つ）
    this.nextTag = 1;
    this.needKey = true;
    this.fmtSent = false;
    this.dec = null; this.cfg = null; this.view = 0;
    this.adtsInflight = 0;   // decodeAudioData に渡して、まだ戻っていないまとまりの数
    this.capDrop = 0;        // 上限を超えて捨てた数（絵・音。Java がまだ取っていない分）
    this.capDropTaken = 0;   // 最後の守りで捨てた、Java が取った絵の数（ふつうは 0）
    this.failSkip = 0;       // 同じ失敗の知らせが溜まっていたので足さなかった数
  }
  /** 上限（これを超えたら古いものから捨てる）。
   *  ふつうは Java が「待っている数」（pending）を見て入れるのを止めるので、ここまで来ない。来るのは Java が取りに来なくなった時。
   *  絵: VideoFrame は GPU のメモリを持ち、開いたままの数が多いと iPad の変換器が止まる。Java がまだ取っていない絵のうち、古い絵を閉じて捨てる（遅れた絵は見せても意味がない）。Java が取った絵は捨てない。
   *  音: 待たせても Java は取りに来ないので、古い分を捨てる（音は少し飛ぶ）。変換器を止めない方を選ぶ */
  static get MAX_FRAMES() { return 16; }
  /** Java が取った絵も含めた最後の守り（ふつうは来ない。ExoPlayer がふだん持つのは 10〜12 枚） */
  static get MAX_FRAMES_HARD() { return 32; }
  static get MAX_OUT() { return 64; }
  hex(s) { if (!s) return null; const b = new Uint8Array(s.length / 2); for (let i = 0; i < b.length; i++) b[i] = parseInt(s.substr(i * 2, 2), 16); return b; }
  fail(m) {
    // 失敗の知らせが Java に取られずに溜まっていたら、足さない（変換器の error が続けて来ても、知らせは 1 つで足りる）
    if (this.out.some(o => o.kind === 3)) { this.failSkip++; return; }
    console.log('[動画] ' + m);
    if (this.host && this.host.ui && this.host.ui.toast && !this.told) { this.told = true; this.host.ui.toast('動画・音: ' + this.mime + ' ' + m); }
    this.out.push({ kind: 3, data: new TextEncoder().encode(String(m)) }); if (this.host) this.host.bump(); }
  codecString() {
    const m = this.mime;
    if (m === 'video/avc') {
      const s = this.curSps || this.csd0;   // 00 00 00 01 67 PP CC LL …（SPS）
      let i = 0; while (s && i + 4 < s.length && !(s[i] === 0 && s[i + 1] === 0 && s[i + 2] === 1)) i++;
      if (s && i + 6 < s.length) { const h = x => x.toString(16).padStart(2, '0'); return 'avc1.' + h(s[i + 4]) + h(s[i + 5]) + h(s[i + 6]); }
      return 'avc1.4d401f';
    }
    if (m === 'video/hevc') return 'hev1.1.6.L120.90';
    if (m === 'video/x-vnd.on2.vp9') return 'vp09.00.51.08';
    if (m === 'video/x-vnd.on2.vp8') return 'vp8';
    if (m === 'video/av01') return 'av01.0.08M.08';
    if (m === 'audio/mp4a-latm') return 'mp4a.40.2';
    if (m === 'audio/opus') return 'opus';
    if (m === 'audio/vorbis') return 'vorbis';
    if (m === 'audio/mpeg') return 'mp3';
    if (m === 'audio/flac') return 'flac';
    return m;
  }
  configure(text, view) {
    const f = {};
    for (const l of text.split('\n')) { const i = l.indexOf('='); if (i > 0) f[l.slice(0, i)] = l.slice(i + 1); }
    this.f = f; this.view = view;
    this.csd0 = this.hex(f['csd-0']); this.csd1 = this.hex(f['csd-1']);
    this.curSps = null; this.curSps = this.paramSet(this.csd0); this.newSps = null;
    const codec = this.codecString();
    if (this.video) {
      if (typeof VideoDecoder === 'undefined') { this.fail('この画面では動画の変換（WebCodecs の VideoDecoder）が使えません'); return -1; }
      this.cfg = { codec };
      if (this.mime === 'video/avc' || this.mime === 'video/hevc') {
        // ExoPlayer は NAL を 00 00 00 01 で区切って（Annex B）渡す。SPS・PPS（csd）は鍵の絵の前に足す
        const parts = [this.csd0, this.csd1].filter(x => x);
        let n = 0; for (const p of parts) n += p.length;
        this.prefix = new Uint8Array(n); let o = 0; for (const p of parts) { this.prefix.set(p, o); o += p.length; }
      }
      if (+f.width > 0) this.cfg.codedWidth = +f.width;
      if (+f.height > 0) this.cfg.codedHeight = +f.height;
      this.make();
    } else {
      this.rate = +f['sample-rate'] || 48000; this.ch = +f['channel-count'] || 2;
      this.cfg = { codec, sampleRate: this.rate, numberOfChannels: this.ch };
      if (this.csd0 && this.mime !== 'audio/mpeg') this.cfg.description = this.csd0;
      if (typeof AudioDecoder === 'undefined') {
        if (this.mime === 'audio/mp4a-latm') { this.adts = true; this.adtsBuf = []; return 0; }
        this.fail('この画面では音の変換（WebCodecs の AudioDecoder）が使えません'); return -1;
      }
      this.make();
    }
    return 0;
  }
  make() {
    // 作り直す時（configure をもう一度呼ばれた・reset に失敗した）は、前の変換器を閉じる（開いたままだと iPad の変換器の数とメモリを使い続ける）。
    // 前の変換器から遅れて出てきた絵・音・失敗は、番号（gen）が違うので受け取らずに閉じる
    this.closeDec();
    const gen = this.gen = (this.gen || 0) + 1;
    const onErr = e => { if (gen === this.gen) this.fail('変換できません: ' + (e && e.message || e)); };
    if (this.video) this.dec = new VideoDecoder({ output: fr => { if (gen === this.gen) this.onFrame(fr); else { this.staleOut = (this.staleOut || 0) + 1; fr.close(); } }, error: onErr });
    else this.dec = new AudioDecoder({ output: ad => { if (gen === this.gen) this.onAudio(ad); else { this.staleOut = (this.staleOut || 0) + 1; ad.close(); } }, error: onErr });
    // 入れたものを変換器が受け取った（待ちが減った）: Java の変換器の係を起こす（次の入れ物を出せる）
    try { this.dec.addEventListener('dequeue', () => this.host.bump()); } catch (e) {}
    try { this.dec.configure(this.cfg); } catch (e) { onErr(e); }
    this.needKey = true;
  }
  onFrame(fr) {
    if (typeof DexBusy !== "undefined" && !this.inFrame) {
      const t0 = performance.now(); this.inFrame = true;
      try { return this.onFrame(fr); } finally { this.inFrame = false; DexBusy.add("動画の絵が出来た", performance.now() - t0); }
    }
    if (!this.fmtSent || fr.displayWidth !== this.w || fr.displayHeight !== this.h) {
      this.w = fr.displayWidth; this.h = fr.displayHeight; this.fmtSent = true;
      this.out.push({ kind: 1, data: new TextEncoder().encode('width=' + this.w + '\nheight=' + this.h + '\n') });
    }
    const tag = this.nextTag++;
    // 開いている絵が多すぎる時（step56b で直した）:
    // Java がもう取った絵（releaseOutputBuffer で出すのを待っている絵）は捨てない。捨てると、アプリが出そうとした絵が消えて動画がかくつく
    // （step56 は 8 枚で、取った絵まで捨てていた。iPad で 2502 枚捨てた）。まだ取られていない絵だけを、古い方から捨てる
    while (this.frames.size >= DexCodec.MAX_FRAMES) {
      const i = this.out.findIndex(o => o.kind === 0 && o.tag && this.frames.has(o.tag));
      if (i < 0) break;
      const old = this.out.splice(i, 1)[0].tag, of = this.frames.get(old);
      this.frames.delete(old); of.close(); this.capDrop++;
    }
    // それでも多すぎる（Java が取ったまま返さない）: 最後の守り。いちばん古い絵を閉じる
    while (this.frames.size >= DexCodec.MAX_FRAMES_HARD) {
      const [old, of] = this.frames.entries().next().value;
      this.frames.delete(old); of.close(); this.capDropTaken++;
    }
    this.frames.set(tag, fr);
    this.out.push({ kind: 0, data: new Uint8Array(0), timeUs: fr.timestamp, tag });
    this.host.bump();
  }
  pushPcm(pcm, rate, ch, timeUs) {
    if (!this.fmtSent || rate !== this.oRate || ch !== this.oCh) {
      this.oRate = rate; this.oCh = ch; this.fmtSent = true;
      this.out.push({ kind: 1, data: new TextEncoder().encode('sample-rate=' + rate + '\nchannel-count=' + ch + '\npcm-encoding=2\n') });
    }
    this.out.push({ kind: 0, data: new Uint8Array(pcm.buffer), timeUs, tag: 0 });
    this.trimOut();
    this.host.bump();
  }
  /** 出来た分（音）が上限を超えたら、古い分を捨てる（形・終わり・失敗の知らせは捨てない） */
  trimOut() {
    let n = 0; for (const o of this.out) if (o.kind === 0) n++;
    while (n > DexCodec.MAX_OUT) {
      const i = this.out.findIndex(o => o.kind === 0); if (i < 0) break;
      const o = this.out.splice(i, 1)[0]; if (o.tag) { const f = this.frames.get(o.tag); if (f) { f.close(); this.frames.delete(o.tag); } }
      this.capDrop++; n--;
    }
  }
  onAudio(ad) {
    if (typeof DexBusy !== "undefined" && !this.inAudio) {
      const t0 = performance.now(); this.inAudio = true;
      try { return this.onAudio(ad); } finally { this.inAudio = false; DexBusy.add("音が出来た", performance.now() - t0); }
    }
    const n = ad.numberOfFrames, ch = ad.numberOfChannels;
    const pcm = new Int16Array(n * ch);
    const plane = new Float32Array(n);
    for (let c = 0; c < ch; c++) {
      try { ad.copyTo(plane, { planeIndex: c, format: 'f32-planar' }); }
      catch (e) {
        // 形を変えられない: そのままの形から読む
        if (ad.format === 's16') { const t = new Int16Array(n * ch); ad.copyTo(t, { planeIndex: 0 }); for (let i = 0; i < n; i++) plane[i] = t[i * ch + c] / 32768; }
        else if (ad.format === 'f32') { const t = new Float32Array(n * ch); ad.copyTo(t, { planeIndex: 0 }); for (let i = 0; i < n; i++) plane[i] = t[i * ch + c]; }
        else if (ad.format === 's16-planar') { const t = new Int16Array(n); ad.copyTo(t, { planeIndex: c }); for (let i = 0; i < n; i++) plane[i] = t[i] / 32768; }
        else ad.copyTo(plane, { planeIndex: c });
      }
      for (let i = 0; i < n; i++) { const v = Math.max(-1, Math.min(1, plane[i])); pcm[i * ch + c] = v < 0 ? v * 32768 : v * 32767; }
    }
    const ts = ad.timestamp, rate = ad.sampleRate; ad.close();
    this.pushPcm(pcm, rate, ch, ts);
  }
  /** Annex B の中の最初の SPS（avc は NAL 7・hevc は NAL 33）を、始まりの印 00 00 01 から次の印の前まで返す。無ければ null */
  paramSet(d) {
    if (!d || (this.mime !== 'video/avc' && this.mime !== 'video/hevc')) return null;
    const hevc = this.mime === 'video/hevc';
    for (let i = 0; i + 3 < d.length; i++) {
      if (d[i] !== 0 || d[i + 1] !== 0 || d[i + 2] !== 1) continue;
      const t = hevc ? (d[i + 3] >> 1) & 63 : d[i + 3] & 31;
      let j = i + 3;
      while (j + 2 < d.length && !(d[j] === 0 && d[j + 1] === 0 && (d[j + 2] === 1 || (d[j + 2] === 0 && j + 3 < d.length && d[j + 3] === 1)))) j++;
      if (j + 2 >= d.length) j = d.length;
      if (t === (hevc ? 33 : 7)) return d.slice(i, j);
      i = j - 1;
    }
    return null;
  }
  /** 絵が AUD で始まっていれば、その次の NAL の始まりの位置。そうでなければ 0 */
  afterAud(d) {
    const hevc = this.mime === 'video/hevc';
    let i = 0; while (i + 3 < d.length && !(d[i] === 0 && d[i + 1] === 0 && d[i + 2] === 1)) i++;
    if (i + 3 >= d.length) return 0;
    const t = hevc ? (d[i + 3] >> 1) & 63 : d[i + 3] & 31;
    if (t !== (hevc ? 35 : 9)) return 0;
    for (let j = i + 3; j + 2 < d.length; j++) {
      if (d[j] === 0 && d[j + 1] === 0 && d[j + 2] === 1) return (j > 0 && d[j - 1] === 0) ? j - 1 : j;
    }
    return 0;
  }
  static same(a, b) { if (!a || !b || a.length !== b.length) return false; for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false; return true; }
  /** ライブ配信などで、途中から絵の大きさ・形（SPS）が変わった時: 鍵の絵の前で変換器を設定し直す（step59）。
   *  前は最初の設定のまま新しい SPS の絵を入れていたので、iPad（Safari）の変換器が「Decoder failure」で止まっていた。
   *  設定し直しは configure だけ（reset・close はしない）。それまでに入れた絵は、前の設定のまま順に出てくる */
  reconfigureFor(sps) {
    this.curSps = sps; this.newSps = null;
    this.cfg = Object.assign({}, this.cfg, { codec: this.codecString() });
    delete this.cfg.codedWidth; delete this.cfg.codedHeight;   // 大きさは新しい SPS が決める（古い大きさを言わない）
    this.reconfigs = (this.reconfigs || 0) + 1;
    if (this.reconfigs <= 5) {
      const m = '[動画] 途中で形が変わったので設定し直します（' + this.cfg.codec + '・' + this.reconfigs + ' 回目）';
      const vm = this.host && this.host.ui && this.host.ui.vm;
      if (vm && vm.emit) vm.emit('[dexvm] ' + m + '\n'); else console.log(m);
    }
    try { this.dec.configure(this.cfg); } catch (e) { this.fail('設定し直せません: ' + (e && e.message || e)); return false; }
    return true;
  }
  isKey(d) {
    const m = this.mime;
    if (!this.video) return true;
    if (m === 'video/avc') {
      for (let i = 0; i + 3 < d.length; i++) {
        if (d[i] === 0 && d[i + 1] === 0 && d[i + 2] === 1) { const t = d[i + 3] & 31; if (t === 5) return true; if (t === 1) return false; i += 2; }
      }
      return false;
    }
    if (m === 'video/hevc') {
      for (let i = 0; i + 3 < d.length; i++) {
        if (d[i] === 0 && d[i + 1] === 0 && d[i + 2] === 1) { const t = (d[i + 3] >> 1) & 63; if (t >= 16 && t <= 23) return true; if (t < 16) return false; i += 2; }
      }
      return false;
    }
    if (m === 'video/x-vnd.on2.vp9') {
      const b = d[0]; const prof = ((b >> 5) & 1) | (((b >> 4) & 1) << 1);
      const bit = prof === 3 ? 2 : 3;   // profile 3 は 1 ビット多い
      return ((b >> bit) & 1) === 0 && ((b >> (bit - 1)) & 1) === 0;
    }
    if (m === 'video/x-vnd.on2.vp8') return (d[0] & 1) === 0;
    if (m === 'video/av01') {
      for (let i = 0; i < d.length;) {
        const h = d[i]; const type = (h >> 3) & 15; const ext = (h >> 2) & 1; const has = (h >> 1) & 1;
        if (type === 1) return true;
        let p = i + 1 + ext; if (!has) break;
        let sz = 0, sh = 0; for (;;) { const x = d[p++]; sz |= (x & 127) << sh; sh += 7; if (!(x & 128)) break; }
        i = p + sz;
      }
      return false;
    }
    return this.needKey;
  }
  input(data, timeUs, flags) {
    if (flags & 2) {   // 設定のかたまり（BUFFER_FLAG_CODEC_CONFIG）: 絵ではない。avc・hevc は鍵の絵の前に足す
      if (this.prefix) this.prefix = data;
      const sps = this.paramSet(data);   // 形が変わったなら、次の鍵の絵の前で設定し直す
      if (sps && !DexCodec.same(sps, this.curSps)) this.newSps = sps;
      return 0;
    }
    if (data.length) {
      if (this.adts) this.adtsPush(data, timeUs);
      else {
        if (!this.dec || this.dec.state === 'closed') return -1;
        const key = this.isKey(data);
        if (!(this.needKey && !key)) {          // 鍵の絵まで飛ばす（変換器は鍵から始める決まり）
          this.needKey = false;
          if (key && this.video && this.dec.state === 'configured') {
            const sps = this.paramSet(data) || this.newSps;
            if (sps && this.curSps && !DexCodec.same(sps, this.curSps) && !this.reconfigureFor(sps)) return -1;
            else if (sps && !this.curSps) this.curSps = sps;
          }
          let bytes = data;
          if (key && this.prefix && this.prefix.length && !this.paramSet(data)) {
            // SPS・PPS を足すのは、絵の中に無い時だけ（step59。HLS の TS の絵は、はじめから中に持っている）。
            // 絵が「区切り」（AUD: avc は 9・hevc は 35）で始まる時は、その後ろに入れる（決まりで AUD は 1 枚の最初。
            // 前に入れると変換器は SPS・PPS だけの空の 1 枚と見て、iPad では「Decoder failure」になることがある）
            const at = this.afterAud(data);
            bytes = new Uint8Array(this.prefix.length + data.length);
            bytes.set(data.subarray(0, at)); bytes.set(this.prefix, at); bytes.set(data.subarray(at), at + this.prefix.length);
          }
          try {
            const init = { type: key ? 'key' : 'delta', timestamp: timeUs, data: bytes };
            this.dec.decode(this.video ? new EncodedVideoChunk(init) : new EncodedAudioChunk(init));
          } catch (e) { this.fail('変換できません: ' + e.message); return -1; }
        }
      }
    }
    if (flags & 4) {   // 終わり（BUFFER_FLAG_END_OF_STREAM）
      const eos = () => { this.out.push({ kind: 2, data: new Uint8Array(0), timeUs: 0, tag: 0 }); this.host.bump(); };
      if (this.adts) this.adtsFlush(true);
      else if (!this.dec) eos();
      else {
        // 終わりの知らせは、待っている間に flush（シーク）・作り直し・release が無かった時だけ出す（古い終わりで次の再生を止めない）
        const d = this.dec, g = this.gen, fg = this.flushGen || 0;
        d.flush().then(() => { if (d === this.dec && g === this.gen && fg === (this.flushGen || 0)) eos(); }, () => {});
      }
    }
    return 0;
  }
  // AudioDecoder の無い Safari: AAC を ADTS にして、まとめて decodeAudioData で戻す
  adtsPush(data, timeUs) {
    const asc = this.csd0 || new Uint8Array([0x12, 0x10]);
    const prof = (asc[0] >> 3) - 1, fi = ((asc[0] & 7) << 1) | (asc[1] >> 7), chc = (asc[1] >> 3) & 15;
    const len = data.length + 7, h = new Uint8Array(len);
    h[0] = 0xff; h[1] = 0xf1; h[2] = (prof << 6) | (fi << 2) | (chc >> 2); h[3] = ((chc & 3) << 6) | (len >> 11);
    h[4] = (len >> 3) & 255; h[5] = ((len & 7) << 5) | 0x1f; h[6] = 0xfc; h.set(data, 7);
    if (!this.adtsBuf.length) this.adtsT0 = timeUs;
    this.adtsBuf.push(h);
    if (this.adtsBuf.length >= 24) this.adtsFlush(false);
  }
  adtsFlush(eos) {
    const parts = this.adtsBuf; this.adtsBuf = [];
    const t0 = this.adtsT0, gen = this.flushGen || 0;
    const done = () => { if (eos && gen === (this.flushGen || 0)) { this.out.push({ kind: 2, data: new Uint8Array(0), timeUs: 0, tag: 0 }); this.host.bump(); } };
    let n = 0; for (const p of parts) n += p.length;
    const all = new Uint8Array(n); let o = 0; for (const p of parts) { all.set(p, o); o += p.length; }
    if (n) this.adtsInflight++;
    this.adtsChain = (this.adtsChain || Promise.resolve()).then(() => {
      if (!n) return done();
      return this.host.audioCtx().decodeAudioData(all.buffer).finally(() => { this.adtsInflight--; this.host.bump(); }).then(buf => {
        if (gen !== (this.flushGen || 0)) return;
        const ch = buf.numberOfChannels, len = buf.length, pcm = new Int16Array(len * ch);
        for (let c = 0; c < ch; c++) { const d = buf.getChannelData(c); for (let i = 0; i < len; i++) { const v = Math.max(-1, Math.min(1, d[i])); pcm[i * ch + c] = v < 0 ? v * 32768 : v * 32767; } }
        this.pushPcm(pcm, buf.sampleRate, ch, t0);
        done();
      }, e => this.fail('音を戻せません: ' + e));
    });
  }
  pending() {
    let n = this.out.length + this.frames.size;
    if (this.dec && this.dec.decodeQueueSize) n += this.dec.decodeQueueSize;
    if (this.adtsBuf) n += this.adtsBuf.length / 24;
    n += this.adtsInflight;   // 戻している途中のまとまりも「待っている」に数える（Java が入れすぎないように）
    return Math.ceil(n);
  }
  flush() {
    this.flushGen = (this.flushGen || 0) + 1;
    for (const f of this.frames.values()) f.close();
    this.frames.clear();
    this.host.unschedule(this);
    this.out = this.out.filter(o => o.kind === 1);
    this.needKey = true;
    if (this.adts) { this.adtsBuf = []; return; }
    if (this.dec && this.dec.state !== 'closed') { try { this.dec.reset(); this.dec.configure(this.cfg); } catch (e) { this.make(); } }
  }
  release() {
    for (const f of this.frames.values()) f.close();
    this.frames.clear(); this.out = [];
    this.host.unschedule(this);
    this.closeDec();
    this.gen = (this.gen || 0) + 1;
  }
  closeDec() {
    if (this.dec && this.dec.state !== 'closed') try { this.dec.close(); } catch (e) {}
    this.dec = null;
  }
  // 絵を出す（releaseOutputBuffer）: Surface の部品の中の <canvas> に描く
  // timeNs: Java が「この時刻に出して」と言った時刻（System.nanoTime の時計）。1 なら今すぐ
  render(tag, show, timeNs) {
    const fr = this.frames.get(tag);
    if (!fr) return;
    this.frames.delete(tag);
    if (!show) { this.host.st.dropped++; fr.close(); return; }
    this.host.schedule(this, fr, this.host.toPageMs(timeNs));
  }
}

class DexAudioTrack {
  constructor(host, id, rate, ch) {
    this.host = host; this.id = id; this.rate = rate; this.ch = ch;
    this.ctx = null; this.gain = null;
    this.segs = [];        // { t0, start, frames, src } まだ鳴り終わっていない分
    this.written = 0;      // 受け取ったフレームの数
    this.played0 = 0;      // segs より前に鳴り終わった数
    this.nextT = 0;
    this.playing = false; this.vol = 1;
    this.cap = Math.round(rate * 0.75);   // ためておける量（0.75 秒）
  }
  ensure() {
    if (this.ctx) return;
    const AC = window.AudioContext || window.webkitAudioContext;
    try { this.ctx = new AC({ sampleRate: this.rate }); } catch (e) { this.ctx = new AC(); }
    this.gain = this.ctx.createGain(); this.gain.gain.value = this.vol; this.gain.connect(this.ctx.destination);
    if (!this.playing) this.ctx.suspend();
    setTimeout(() => { if (this.ctx) this.host.watchUnlock(this); }, 500);
  }
  queued() { return this.written - this.position(); }
  /** 耳に届いている位置と、その時刻（ページの performance.now() の ms）。getOutputTimestamp があればそれで（スピーカーまでの遅れも入る） */
  stamp() {
    if (!this.ctx) return [this.played0, performance.now()];
    let ct = this.ctx.currentTime, pt = performance.now();
    try {
      const o = this.ctx.getOutputTimestamp && this.ctx.getOutputTimestamp();
      if (o && o.performanceTime > 0 && o.contextTime > 0 && Math.abs(o.performanceTime - pt) < 1000) { ct = o.contextTime; pt = o.performanceTime; }
      else if (this.ctx.outputLatency > 0 || this.ctx.baseLatency > 0) ct = Math.max(0, ct - (this.ctx.outputLatency || 0) - (this.ctx.baseLatency || 0));
    } catch (e) {}
    return [this.position(ct), pt];
  }
  position(at) {
    if (!this.ctx) return this.played0;
    const now = this.ctx.currentTime, t = at === undefined ? now : at;
    if (at !== undefined) {   // 前の時刻の位置（segs は消さない）
      const pg = this.prevSeg;
      if (pg && t >= pg.t0 && t < pg.t0 + pg.frames / this.rate) return pg.start + Math.floor((t - pg.t0) * this.rate);
      for (const g of this.segs) {
        if (t < g.t0) return g.start;
        if (t < g.t0 + g.frames / this.rate) return g.start + Math.floor((t - g.t0) * this.rate);
      }
      return this.segs.length ? this.segs[this.segs.length - 1].start + this.segs[this.segs.length - 1].frames : this.played0;
    }
    while (this.segs.length && this.segs[0].t0 + this.segs[0].frames / this.rate <= now) { this.played0 = this.segs[0].start + this.segs[0].frames; this.prevSeg = this.segs.shift(); }
    if (this.segs.length && this.segs[0].t0 <= now) return Math.min(this.segs[0].start + this.segs[0].frames, this.segs[0].start + Math.floor((now - this.segs[0].t0) * this.rate));
    return this.played0;
  }
  write(bytes) {
    this.ensure();
    const ch = this.ch, all = Math.floor(bytes.length / (2 * ch));
    const n = Math.min(all, Math.max(0, this.cap - this.queued()));
    if (n <= 0) return 0;
    const pcm = new Int16Array(bytes.buffer, bytes.byteOffset, n * ch);
    const buf = this.ctx.createBuffer(ch, n, this.ctx.sampleRate === this.rate ? this.rate : this.rate);
    for (let c = 0; c < ch; c++) { const d = buf.getChannelData(c); for (let i = 0; i < n; i++) d[i] = pcm[i * ch + c] / 32768; }
    const src = this.ctx.createBufferSource(); src.buffer = buf; src.connect(this.gain);
    const now = this.ctx.currentTime;
    if (this.nextT < now + 0.02) this.nextT = now + 0.02;   // 途切れた: 少し先から鳴らす
    src.start(this.nextT);
    this.segs.push({ t0: this.nextT, start: this.written, frames: n, src });
    this.nextT += n / this.rate;
    this.written += n;
    return n * ch * 2;
  }
  play() {
    this.playing = true; this.ensure(); this.ctx.resume().catch(() => {});
    // 一度だけ、音の様子をログに（iPad で音が出ない時の調べ用）
    if (!this.host.audioReported && this.host.ui.toast) setTimeout(() => {
      if (this.host.audioReported || !this.ctx) return;
      this.host.audioReported = true;
      const as = navigator.audioSession ? navigator.audioSession.type + '/' + navigator.audioSession.state : 'なし';
      this.host.ui.toast('音の様子: ' + this.ctx.state + '・時刻 ' + this.ctx.currentTime.toFixed(2) + ' 秒・' + this.ctx.sampleRate + 'Hz・受け取り ' +
        (this.written / this.rate).toFixed(2) + ' 秒・音量 ' + this.vol + '・audioSession ' + as);
    }, 2000);
  }
  pause() { this.playing = false; if (this.ctx) this.ctx.suspend(); }
  flush() {
    for (const s of this.segs) try { s.src.stop(); } catch (e) {}
    this.segs = []; this.written = 0; this.played0 = 0; this.nextT = 0; this.prevSeg = null;
  }
  release() { this.flush(); if (this.ctx) this.ctx.close(); this.ctx = null; }
  setVolume(v) { this.vol = v; if (this.gain) this.gain.gain.value = v; }
}

class DexMediaHost {
  constructor(ui) {
    this.ui = ui; this.items = new Map(); this.nextId = 1;
    window.__dexmedia = this;   // 調べもの用
    this.evCell = null;         // スレッドありの版: 知らせの番号（共有メモリ。Java の変換器の係が Worker の中で待っている）
    this.epochClock = false;    // スレッドありの版の System.nanoTime は timeOrigin を足した時計
    this.queue = [];            // 出す時刻を待っている絵 { c, fr, at }
    this.st = { shown: 0, dropped: 0, skipped: 0, early: 0, late: 0, lateMs: 0, gaps: 0, lastShow: 0, calls: 0 };
    // iPad: Web Audio を「再生」の音にする（ふつうは「まわりの音」で、消音の設定などで鳴らない）
    try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) {}
    // この画面で本当に変換できる形を先に調べる（本物の MediaCodecList のように、変換器の一覧を端末の力に合わせる）。
    // iPad の Safari は VideoDecoder があっても VP9 などを変換できないことがある
    this.support = new Map();
    const probes = [
      ['video/avc', 'avc1.42E01E'], ['video/hevc', 'hvc1.1.6.L93.B0'], ['video/x-vnd.on2.vp9', 'vp09.00.10.08'],
      ['video/x-vnd.on2.vp8', 'vp8'], ['video/av01', 'av01.0.04M.08'],
      ['audio/mp4a-latm', 'mp4a.40.2', 44100], ['audio/opus', 'opus', 48000], ['audio/mpeg', 'mp3', 44100],
    ];
    const waits = [];
    const report = () => {
      if (!this.ui.toast) return;
      const yes = [...this.support].filter(e => e[1]).map(e => e[0].replace(/^(video|audio)\/(x-vnd\.on2\.)?/, ''));
      this.ui.toast('変換できる動画・音の形: ' + (yes.join(' ') || 'なし'));
    };
    for (const [mime, codec, rate] of probes) {
      let ok = r => { this.support.set(mime, r && r.supported ? 1 : 0); };
      let no = () => this.support.set(mime, 0);
      waits.push(new Promise(res => { const o = ok, n = no; ok = r => { o(r); res(); }; no = () => { n(); res(); }; }));
      try {
        if (mime.startsWith('video/')) {
          if (typeof VideoDecoder === 'undefined' || !VideoDecoder.isConfigSupported) { no(); continue; }
          VideoDecoder.isConfigSupported({ codec, codedWidth: 640, codedHeight: 360 }).then(ok, no);
        } else {
          if (typeof AudioDecoder === 'undefined' || !AudioDecoder.isConfigSupported) { ok({ supported: mime === 'audio/mp4a-latm' }); continue; }
          AudioDecoder.isConfigSupported({ codec, sampleRate: rate, numberOfChannels: 2 }).then(ok, no);
        }
      } catch (e) { no(); }
    }
    Promise.all(waits.map(w => Promise.race([w, new Promise(r => setTimeout(r, 3000))]))).then(report);
    // iPad では、タップのあとでないと音が出ないことがある: 止まっていたら次のタップで動かす
    document.addEventListener('pointerup', () => {
      for (const t of this.items.values()) if (t instanceof DexAudioTrack && t.playing && t.ctx && t.ctx.state === 'suspended') t.ctx.resume().catch(() => {});
    }, true);
  }
  /** Java の変換器の係を起こす（出来たもの・空いた入れ物ができた） */
  bump() { this.pubAll(); const c = this.evCell; if (c) { Atomics.add(c, 0, 1); Atomics.notify(c, 0); } }
  /** スレッドありの版: 変換器ごとの「出来た数・待っている数」を共有メモリに書く（Worker がページに聞かずに済むように）
   *  1 個 3 つ: [番号, 出来た数, 待っている数]。番号の下 8 ビットで場所を決める */
  pub(id, it) {
    const t = this.stab; if (!t || !(id > 0)) return;
    const k = (id & 255) * 3;
    if (!it || !(it instanceof DexCodec)) { if (Atomics.load(t, k) === id) Atomics.store(t, k, 0); return; }
    Atomics.store(t, k + 1, it.out.length); Atomics.store(t, k + 2, it.pending()); Atomics.store(t, k, id);
  }
  pubAll() { if (this.stab) for (const [id, it] of this.items) this.pub(id, it); }
  /** System.nanoTime の時刻 → ページの performance.now() の ms（1 や変な時刻は「今」） */
  toPageMs(ns) {
    const now = performance.now();
    if (!(ns > 1)) return now;
    let ms = ns / 1e6;
    if (this.epochClock) ms -= performance.timeOrigin;
    return Math.abs(ms - now) < 2000 ? ms : now;
  }
  /** 絵を、言われた時刻の画面の更新で出す（本物の SurfaceFlinger と同じく、早すぎる絵は待たせる） */
  schedule(c, fr, at) {
    this.queue.push({ c, fr, at });
    // 待たせすぎない（ページの外のメモリを食う）: 古い順に出して捨てる
    while (this.queue.length > 6) { const q = this.queue.shift(); this.show(q, performance.now()); }
    if (!this.raf) this.raf = requestAnimationFrame(t => this.tick(t));
  }
  unschedule(c) {
    this.queue = this.queue.filter(q => { if (q.c !== c) return true; q.fr.close(); return false; });
  }
  tick() {
    this.raf = 0;
    const now = performance.now();
    // 次の画面の更新（約 16ms 後）までに出す時刻になる絵のうち、いちばん新しいものを出す。それより古いものは出さずに捨てる
    let pick = -1;
    for (let i = 0; i < this.queue.length; i++) if (this.queue[i].at <= now + 12) pick = i;
    if (pick >= 0) {
      const old = this.queue.splice(0, pick + 1), q = old.pop();
      for (const o of old) { this.st.skipped++; o.fr.close(); }
      this.show(q, now);
    }
    if (this.queue.length) this.raf = requestAnimationFrame(t => this.tick(t));
  }
  show(q, now) {
    if (typeof DexBusy !== "undefined" && !this.inShow) {
      const t0 = performance.now(); this.inShow = true;
      try { return this.show(q, now); } finally { this.inShow = false; DexBusy.add("動画の絵を出す", performance.now() - t0); }
    }
    const st = this.st, d = now - q.at;
    if (d > 40) { st.late++; st.lateMs += d; } else if (d < -20) st.early++;
    if (st.lastShow && now - st.lastShow > 100) st.gaps++;
    st.lastShow = now; st.shown++;
    this.draw(q.c.view, q.fr);
    q.fr.close();
  }
  /** ページの中で動画・音が持っているもの（wasm の外のメモリの手がかり） */
  stats() {
    let codecs = 0, frames = 0, fpx = 0, outB = 0, outN = 0, q = 0, tracks = 0, segs = 0, sB = 0, inflight = 0, capDrop = 0, capTaken = 0, failSkip = 0;
    for (const t of this.items.values()) {
      if (t instanceof DexCodec) {
        codecs++; frames += t.frames.size;
        for (const f of t.frames.values()) fpx += (f.codedWidth || 0) * (f.codedHeight || 0) * 1.5;
        for (const o of t.out) { outB += o.data ? o.data.byteLength : 0; outN++; }
        if (t.dec && t.dec.decodeQueueSize) q += t.dec.decodeQueueSize;
        inflight += (t.adtsInflight || 0) + (t.adtsBuf ? t.adtsBuf.length / 24 : 0); capDrop += t.capDrop || 0; capTaken += t.capDropTaken || 0; failSkip += t.failSkip || 0;
      } else if (t instanceof DexAudioTrack) {
        tracks++; segs += t.segs.length;
        for (const g of t.segs) sB += g.frames * t.ch * 4;
      }
    }
    const mb = b => Math.round(b / 104857.6) / 10;
    // 前の記録からの、絵の出し方（出した・Java が出さずに捨てた・重なって捨てた・遅れた）と、ページへの頼みの数
    const s = this.st, dt = Math.max(1, (performance.now() - (this.stAt || performance.now() - 1)) / 1000);
    this.stAt = performance.now();
    let show = '';
    if (s.shown || s.dropped || s.calls) {
      show = '・絵を出した ' + s.shown + ' 枚（1 秒に ' + Math.round(s.shown / dt) + '）・出さずに捨てた ' + s.dropped + '・重なって捨てた ' + s.skipped +
        '・40ms より遅れた ' + s.late + (s.late ? '（平均 ' + Math.round(s.lateMs / s.late) + 'ms）' : '') + '・早すぎた ' + s.early + '・0.1 秒より空いた ' + s.gaps +
        '・ページへの頼み 1 秒に ' + Math.round(s.calls / dt);
      const names = { 3: '入れる', 4: '出来たか', 14: '出来たか・取る', 5: '取る', 6: '出す', 9: '待ち数', 21: '音を書く', 26: '音の位置' };
      const top = Object.entries(s.byOp || {}).sort((x, y) => y[1] - x[1]).slice(0, 4);
      if (top.length) show += '（' + top.map(([k, v]) => (names[k] || '#' + k) + ' ' + Math.round(v / dt)).join('・') + '）';
      if (this.stab) show += '・Worker で済ませた 1 秒に ' + Math.round(Atomics.exchange(this.stab, 768, 0) / dt);
      Object.assign(s, { shown: 0, dropped: 0, skipped: 0, early: 0, late: 0, lateMs: 0, gaps: 0, calls: 0, byOp: {} });
    }
    return '変換器 ' + codecs + ' 個（絵 ' + frames + ' 枚 ' + mb(fpx) + ' MB・変換待ち ' + q + '・AAC を戻し中 ' + Math.ceil(inflight) + '・出来た分 ' + outN + ' 個 ' + mb(outB) + ' MB・上限で捨てた ' + capDrop + '（受け取った絵を最後の守りで捨てた ' + capTaken + '）・重ねなかった失敗 ' + failSkip + '）・絵を出す順番待ち ' + this.queue.length +
      '・音 ' + tracks + ' 個（' + segs + ' 切れ ' + mb(sB) + ' MB）' + show;
  }
  audioCtx() { if (!this.ac) { const AC = window.AudioContext || window.webkitAudioContext; this.ac = new AC(); } return this.ac; }
  watchUnlock(t) {
    if (t.ctx.state === 'suspended' && t.playing && !this.told && this.ui.toast) { this.told = true; this.ui.toast('音が出ないときは画面をタップしてください', 1); }
  }
  draw(viewId, fr) {
    // 本物モード: 描く先は Surface の層（ページの canvas。番号は層の番号）
    if (this.ui.videoCanvas) {
      const cv = this.ui.videoCanvas(viewId);
      if (!cv) return;
      const W = cv.width, H = cv.height, g = cv.getContext('2d');
      const fw = fr.displayWidth, fh = fr.displayHeight;
      const s = Math.min(W / fw, H / fh), dw = fw * s, dh = fh * s;
      g.fillStyle = '#000'; g.fillRect(0, 0, W, H);
      g.drawImage(fr, (W - dw) / 2, (H - dh) / 2, dw, dh);
      return;
    }
    const el = this.ui.els.get(viewId);
    if (!el) return;
    let cv = el.querySelector(':scope > canvas.dexvideo');
    if (!cv) {
      cv = document.createElement('canvas'); cv.className = 'dexvideo';
      el.insertBefore(cv, el.firstChild);
      el.style.overflow = 'hidden';
    }
    const W = Math.max(1, Math.round(el.clientWidth * 2)), H = Math.max(1, Math.round(el.clientHeight * 2));
    if (cv.width !== W || cv.height !== H) { cv.width = W; cv.height = H; }
    const g = cv.getContext('2d');
    const fw = fr.displayWidth, fh = fr.displayHeight;
    const s = Math.min(W / fw, H / fh), dw = fw * s, dh = fh * s;
    g.fillStyle = '#000'; g.fillRect(0, 0, W, H);
    g.drawImage(fr, (W - dw) / 2, (H - dh) / 2, dw, dh);
  }
  text(buf) { return new TextDecoder().decode(buf.slice()); }   // 共有メモリのままでは読めないので写す
  call(op, id, ptr, len, a, b) {
    const u8 = this.ui.vm.u8(); ptr >>>= 0;
    return this.callBuf(op, id, u8.subarray(ptr, ptr + len), a, b);
  }
  /** 頼みを 1 つ受ける。buf は Swift の入れ物（読み書きする）。スレッドありの版は共有メモリの写しで来る */
  callBuf(op, id, buf, a, b) {
    const r = this.callBuf0(op, id, buf, a, b);
    if (this.stab) { if (op === 1) this.pub(r, this.items.get(r)); else this.pub(id, this.items.get(id)); }
    return r;
  }
  callBuf0(op, id, buf, a, b) {
    // 100 番台は WebView（webview.js）
    if (op >= 100 && op < 200 && typeof DexWebViewHost !== 'undefined') return DexWebViewHost.shared(this.ui).call(op, id, buf, a, b);
    if (this.ui.drain) this.ui.drain();   // 絵を出す部品ができているように
    const it = this.items.get(id);
    this.st.calls++;
    const bo = this.st.byOp || (this.st.byOp = {}); bo[op] = (bo[op] || 0) + 1;
    try {
      switch (op) {
        case 1: {   // 変換器を作る（mime）。使えなければ -1
          const mime = this.text(buf);
          const v = mime.startsWith('video/');
          if (v && typeof VideoDecoder === 'undefined') return -1;
          if (!v && typeof AudioDecoder === 'undefined' && mime !== 'audio/mp4a-latm') return -1;
          const nid = this.nextId++; this.items.set(nid, new DexCodec(this, nid, mime)); return nid;
        }
        case 11: {   // この mime を変換できるか（1 / 0）
          const mime = this.text(buf);
          if (this.support.has(mime)) return this.support.get(mime);   // 先に調べた答え
          if (mime.startsWith('video/')) return typeof VideoDecoder !== 'undefined' ? 1 : 0;
          return (typeof AudioDecoder !== 'undefined' || mime === 'audio/mp4a-latm') ? 1 : 0;
        }
        case 2: return it ? it.configure(this.text(buf), b) : -1;
        case 3: return it ? it.input(buf.slice(), a, b) : -1;
        case 4: {   // 次の出力があるか: 見出し 24 バイト（種類・大きさ・時刻・札・待っている数）
          if (!it) return -1;
          const dv = buf.length >= 24 ? new DataView(buf.buffer, buf.byteOffset, 24) : null;
          if (dv) dv.setInt32(20, it.pending(), true);
          if (!it.out.length || !dv) return -1;
          const o = it.out[0];
          dv.setInt32(0, o.kind, true); dv.setInt32(4, o.data.length, true); dv.setFloat64(8, o.timeUs || 0, true); dv.setInt32(16, o.tag || 0, true);
          return 0;
        }
        case 14: {   // 4 と 5 を 1 回で: 見出し 24 バイトのあとに中身を書いて取る（入りきらなければ見出しだけで 0）
          if (!it) return -1;
          const dv = buf.length >= 24 ? new DataView(buf.buffer, buf.byteOffset, 24) : null;
          if (!dv) return -1;
          dv.setInt32(20, it.pending(), true);
          if (!it.out.length) return -1;
          const o = it.out[0];
          dv.setInt32(0, o.kind, true); dv.setInt32(4, o.data.length, true); dv.setFloat64(8, o.timeUs || 0, true); dv.setInt32(16, o.tag || 0, true);
          if (o.data.length > buf.length - 24) return 0;
          it.out.shift(); buf.set(o.data, 24); dv.setInt32(20, it.pending(), true);
          return 1;
        }
        case 5: {   // 出力を取る（中身を書く）
          if (!it || !it.out.length) return -1;
          const o = it.out.shift(); buf.set(o.data.subarray(0, Math.min(buf.length, o.data.length))); return o.data.length;
        }
        case 6: if (it) it.render(b, a !== 0, a); return 0;
        case 7: if (it) it.flush(); return 0;
        case 8: if (it) { it.release(); this.items.delete(id); } return 0;
        case 9: return it ? it.pending() : 0;
        case 10: if (it) it.view = b; return 0;
        case 20: { const nid = this.nextId++; this.items.set(nid, new DexAudioTrack(this, nid, a | 0, b)); return nid; }
        case 21: return it ? it.write(buf.slice()) : -1;
        case 22: if (it) it.play(); return 0;
        case 23: if (it) it.pause(); return 0;
        case 24: if (it) it.flush(); return 0;
        case 25: if (it) { it.release(); this.items.delete(id); } return 0;
        case 26: {   // 鳴った位置。a=1 なら、それが耳に届いた時刻（System.nanoTime の ns）も buf に書く
          if (!it) return 0;
          if (a === 1 && buf.length >= 8) {
            const [pos, pt] = it.stamp();
            const ms = this.epochClock ? performance.timeOrigin + pt : pt;
            new DataView(buf.buffer, buf.byteOffset, 8).setBigInt64(0, BigInt(Math.round(ms * 1e6)), true);
            return pos;
          }
          return it.position();
        }
        case 27: if (it) it.setVolume(a / 1000); return 0;   // 1000 倍で来る
      }
    } catch (e) { console.log('[動画] ' + op + ': ' + (e && e.stack || e)); return -1; }
    return -1;
  }
}
