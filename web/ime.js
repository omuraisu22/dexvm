// ───────── キーボード（本物モードの IME 役） ─────────
// 右下の ⌨ ボタンはいつも出ていて、押せばアプリが頼んでいなくてもキーボードが出る。
// アプリの文字の欄が「キーボードを出して」と頼む（dexvm.sys.Ime → 描画の命令 K）と、見えない textarea に入って
// iPad のキーボード（日本語の変換も）を出す。打った文字は Android の InputConnection の形（確定・変換中・消す・決定）で VM に送る。
// send(op, text, a, b): 0 確定・1 変換中・2 変換を終える・3 消す（a 前・b 後）・4 決定・5 キー（a キーの番号）・6 キーボードの高さ（a px）
class DexIme {
  constructor(screen, send, log) {
    this.screen = screen; this.send = send; this.log = log || (() => {});
    this.on = false; this.composing = false;
    const ta = this.ta = document.createElement("textarea");
    ta.setAttribute("autocomplete", "off"); ta.setAttribute("autocorrect", "off");
    ta.spellcheck = false;
    // ⌨ の丸いボタンは、この textarea そのもの（iPad は指で直接さわった入力欄にしかキーボードを出さないことがあるため）。
    // 入力中は 2px の見えない大きさにする（16px より小さい字だと iPad が拡大する）
    ta.placeholder = "⌨";
    this.hiddenCss = "position:absolute;left:0;top:0;width:2px;height:2px;opacity:0;border:0;padding:0;margin:0;resize:none;font-size:16px;z-index:2147483000;caret-color:transparent;color:transparent;background:transparent;outline:none;overflow:hidden";
    this.buttonCss = "position:absolute;right:10px;bottom:10px;width:48px;height:48px;opacity:1;border:0;border-radius:24px;padding:10px 0 0;margin:0;resize:none;font-size:22px;line-height:28px;text-align:center;z-index:2147483000;caret-color:transparent;color:transparent;background:rgba(60,60,60,.6);outline:none;overflow:hidden;-webkit-user-select:text;user-select:text";
    // ⌨ のボタンはいつも見せる（アプリが頼まない時も、押せばキーボードが出る）。入力中だけ隠す
    ta.style.cssText = this.buttonCss;
    const st = document.createElement("style");
    st.textContent = "textarea.dexime::placeholder{color:#fff;opacity:1}";
    document.head.appendChild(st);
    ta.className = "dexime";
    const host = screen.parentElement || document.body;
    if (getComputedStyle(host).position === "static") host.style.position = "relative";
    host.appendChild(ta);
    ta.addEventListener("compositionstart", () => { this.composing = true; });
    ta.addEventListener("compositionupdate", e => { this.send(1, e.data || "", 0, 0); });
    ta.addEventListener("compositionend", e => {
      this.composing = false;
      if (e.data) this.send(0, e.data, 0, 0); else this.send(2, "", 0, 0);
      setTimeout(() => { if (!this.composing) ta.value = ""; }, 0);
    });
    ta.addEventListener("keydown", e => {
      if (e.isComposing || e.keyCode === 229 || this.composing) return;
      const k = { Backspace: -1, Delete: -2, Enter: -3, ArrowLeft: 21, ArrowRight: 22, ArrowUp: 19, ArrowDown: 20, Tab: 61, Escape: -4 }[e.key];
      if (k === undefined) return;
      e.preventDefault();
      if (k === -1) this.send(3, "", 1, 0);
      else if (k === -2) this.send(3, "", 0, 1);
      else if (k === -3) this.send(4, "", 0, 0);
      else if (k === -4) this.send(5, "", 4, 0);     // 戻る
      else this.send(5, "", k, 0);
    });
    ta.addEventListener("beforeinput", e => {
      if (e.isComposing || this.composing || /Composition/.test(e.inputType)) return;
      switch (e.inputType) {
        case "insertText": case "insertReplacementText": case "insertFromPaste": case "insertFromDrop": {
          const t = e.data != null ? e.data : (e.dataTransfer ? e.dataTransfer.getData("text/plain") : "");
          if (t) this.send(0, t, 0, 0);
          break;
        }
        case "insertLineBreak": case "insertParagraph": this.send(4, "", 0, 0); break;
        case "deleteContentBackward": case "deleteWordBackward": this.send(3, "", 1, 0); break;
        case "deleteContentForward": this.send(3, "", 0, 1); break;
        default: return;
      }
      e.preventDefault();
    });
    ta.addEventListener("input", () => { if (!this.composing) ta.value = ""; });
    ta.addEventListener("blur", () => { this.log("入力欄から出た"); ta.style.cssText = this.buttonCss; });
    ta.addEventListener("focus", () => {
      this.log(this.on ? "入力欄に入った" : "⌨ でキーボードを出した（アプリは頼んでいない。打った字はキーとして送る）");
      if (!this.on) { ta.inputMode = "text"; ta.setAttribute("autocapitalize", "off"); ta.setAttribute("enterkeyhint", "enter"); }
      ta.style.cssText = this.hiddenCss;
    });
    // キーボードが画面のどれだけをふさいでいるか（iPad は見える高さ visualViewport が縮む）を Android に知らせる（op 6、px）。
    // 本物の Android の IME の窓の高さにあたり、アプリは自分でずらす（adjustPan）か縮む（adjustResize）
    this.scale = 2; this.cover = 0;
    if (window.visualViewport) {
      const report = () => {
        const vv = visualViewport, r = screen.getBoundingClientRect();
        let c = Math.max(0, Math.min(r.height, r.bottom - (vv.offsetTop + vv.height)));
        if (c < 40) c = 0;   // 小さなずれ（予測の帯だけなど）は無視
        const px = Math.round(c * this.scale);
        if (Math.abs(px - this.cover) < 4) return;
        this.log(px > 0 ? "キーボードが画面の下 " + Math.round(c) + "px をふさいでいる（見える高さ " + Math.round(vv.height) + "）" : "キーボードがしまわれた");
        this.cover = px;
        this.send(6, "", px, 0);
      };
      visualViewport.addEventListener("resize", report);
      visualViewport.addEventListener("scroll", report);
      window.addEventListener("resize", report);
    }
    // 画面を押した時（ユーザーの操作の中）なら、iPad でもキーボードを出せる
    screen.addEventListener("pointerup", () => { if (this.on && document.activeElement !== ta) this.focus(); });
  }

  focus() {
    try { this.ta.focus({ preventScroll: true }); } catch (e) { this.ta.focus(); }
  }

  /** アプリから: 出す・しまう（inputType・imeOptions は Android の EditorInfo） */
  show(on, inputType, imeOptions) {
    this.on = on;
    const ta = this.ta;
    if (!on) {
      if (document.activeElement === ta) ta.blur();
      ta.style.cssText = this.buttonCss;
      return;
    }
    // キーボードの種類（EditorInfo.inputType → inputmode・大文字）
    const cls = inputType & 0xf, vari = inputType & 0xff0;
    ta.inputMode = cls === 2 ? ((inputType & 0x2000) ? "decimal" : "numeric") : cls === 3 ? "tel" : (cls === 1 && (vari === 0x20 || vari === 0xd0)) ? "email" : (cls === 1 && vari === 0x10) ? "url" : "text";
    ta.setAttribute("autocapitalize", (inputType & 0x1000) ? "characters" : (inputType & 0x2000) && cls === 1 ? "words" : (inputType & 0x4000) ? "sentences" : "off");
    const act = imeOptions & 0xff;
    ta.setAttribute("enterkeyhint", ({ 2: "go", 3: "search", 4: "send", 5: "next", 6: "done", 7: "previous" })[act] || ((inputType & 0x20000) ? "enter" : "done"));
    ta.value = "";
    this.focus();
    // iPad は操作の外からはキーボードを出さないので、出ていなければボタンを見せる
    setTimeout(() => { if (this.on && document.activeElement !== ta) ta.style.cssText = this.buttonCss; }, 50);
  }
}
