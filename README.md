# DexVM

**日本語** | [English](README.en.md)

iPad の Swift Playgrounds アプリの中で、Android アプリ（APK）を動かすための自作の実行環境です。
ブラウザで試せるデモもあります: **https://omuraisu22.github.io/dexvm/**

## できること（いまの状態）

- APK の `classes.dex` を Swift で書いたインタプリタで実行（Swift → wasm。1 スレッド版 `dexvm.wasm` とスレッドあり版 `dexvm-mt.wasm`）
- よく使う Java のメソッドを wasm に直す JIT（第 1 段）
- **本物モード:** Android 17 の本物の `framework.jar` などをそのまま読み込み、システム側のサービス（ActivityManager・ActivityTaskManager・PackageManager・WindowManager など）は `sysjar/` に Java で自前に作って答える
- **自前部品モード（古い方）:** `framework/` の自前の Android 部品で動かす（本物の端末ファイルなしで動く小さなアプリ向け）
- 画面は canvas に描き、タッチ・キーボード・音・動画（WebCodecs）・ファイル保存に対応
- ネイティブライブラリ（`.so`）: ARM64 の CPU エミュ（NEON 含む）・ELF の読み込み・bionic の代わり・JNI の橋・ARM64 → wasm の JIT
- iPad 実機で、動画アプリの NewPipe が検索から動画の再生まで動いている

まだ実験段階です。動かないアプリもたくさんあります。Google Play 開発者サービスに頼るアプリは動きません。

## フォルダ

| 場所 | 中身 |
|---|---|
| `Package.swift`, `Sources/DexVM/` | DexVM 本体（Swift）。`Native/` は .so（ARM64）の係 |
| `Sources/ArmSIMD/` | NEON（AdvSIMD）の命令 |
| `Sources/dexwasm/` | wasm の入り口（ページから呼ばれる関数） |
| `Sources/dexrun/` | PC（Linux / macOS）で試すためのコマンド |
| `Sources/CThreads/` | スレッドありの wasm 用の pthread のつなぎ |
| `Sources/CSQLite/` | SQLite 3.54.1（パブリックドメイン。そのまま同梱） |
| `sysjar/` | 本物モード用のシステムサービス（Java）→ `dexvm-sys.jar` |
| `framework/` | 自前部品モード用の Android 部品（Java）→ `dexvm-framework.jar` |
| `web/` | WKWebView の中で動くページ（JS）。`tools/mkpage.py` で `app/DexVMPage.swift` に埋め込む |
| `app/` | Swift Playgrounds のアプリ側（My App に入れるファイル） |
| `docs/` | GitHub Pages のサイト（紹介ページと、ブラウザ版デモ `docs/demo/`） |
| `docs/demo/android17/` | デモに付けている Android 17 のファイル（AOSP だけから作った物。ライセンスは中の `NOTICES/`） |
| `tests/` | 試験用の小さなアプリ・Java・C のソース（ビルドした APK は入れていません） |
| `tools/`, `scripts/` | ページの組み立て・wasm の確認・試験の道具 |

## 作り方

### 別に用意するもの（このリポジトリには入っていません）

- **Swift 6.1** と wasm の SDK 2 つ: `6.1-RELEASE-wasm32-unknown-wasi`、`6.1-RELEASE-wasm32-unknown-wasip1-threads`（swift.org で配られています）
- **Java（javac 8 以上）**、Android SDK の **`android.jar`（API 34）** と **`r8.jar`（d8）** … `sysjar`・`framework`・試験アプリのビルド用。試験アプリにはさらに `aapt2` と clang（aarch64）
- **`fwstubs.jar`** … 本物モードの隠し API に合わせるための型だけの jar。端末の dex から `scripts/home-scripts/dexstubs.py` で作ります
- **Android 17 の端末ファイル**（本物モードで使う `android17/` フォルダ）… Google の著作物なので、このリポジトリには入れていません。
  `tools/android17/fetch_android17.py` が、Google の Android SDK のエミュレータ用システムイメージ（`system-images;android-37.0;google_apis;x86_64`）を dl.google.com から落として、要る 1418 個（ブートクラスパスの jar 52 個、`framework-res.apk`、フォント、CA 証明書、タイムゾーンなど）を取り出し、sha256 で確かめます。くわしくは [tools/android17/README.md](tools/android17/README.md)。
  - 代わりに、オープンソースの物だけで作る道具もあります: `tools/android17-aosp/build_aosp_android17.py`（Robolectric の android-all 17 と AOSP の libcore などから作る。ブラウザ版デモに付けているのはこれ）。くわしくは [tools/android17-aosp/README.md](tools/android17-aosp/README.md)。

スクリプトの中の `/home/user/...` は作った時の機械の場所です。ご自分の環境に合わせて直してください（ツールの場所は各 `build.sh` の先頭の `T=` で決めています）。

### wasm（iPad とブラウザ用）

```sh
# スレッドあり版
swift build -c release --swift-sdk 6.1-RELEASE-wasm32-unknown-wasip1-threads --product dexwasm \
  -Xswiftc -DDEXVM_THREADS -Xlinker --max-memory=4294967296
# 1 スレッド版
swift build -c release --swift-sdk 6.1-RELEASE-wasm32-unknown-wasi --product dexwasm
# デバッグ情報を落として dexvm-mt.wasm / dexvm.wasm にする
python3 scripts/home-scripts/wasmstrip.py .build/wasm32-unknown-wasip1-threads/release/dexwasm.wasm dexvm-mt.wasm
python3 scripts/home-scripts/wasmstrip.py .build/wasm32-unknown-wasi/release/dexwasm.wasm dexvm.wasm
```

まとめて作る例は `scripts/tmp/bw64.sh` にあります。

### dexvm-sys.jar・dexvm-framework.jar

```sh
sysjar/build.sh      # → sysjar/out/dexvm-sys.jar（android.jar・fwstubs.jar・r8.jar を使う）
framework/build.sh   # → framework/out/dexvm-framework.jar
```

### ページ

`web/` を直したら `python3 tools/mkpage.py` で `app/DexVMPage.swift` を作り直します（`DexVMPage.swift` は手で直さない）。
ブラウザ版デモのページは、そのあと `python3 tools/mkdemo.py` で `docs/demo/run.html` に写します。

### iPad アプリ

1. Swift Playgrounds で新しいアプリ（My App）を作り、`app/` の Swift ファイルを全部入れる
2. 「ファイル」アプリの DexVM 用フォルダに `dexvm.wasm`・`dexvm-mt.wasm`・`dexvm-sys.jar`、本物モード用の `android17/`（端末と同じ並び）、動かしたい APK を置く
3. アプリでフォルダを選び、APK を選んで「実行」（.so を速く動かすときは「JIT で実行」）

### PC で試す

```sh
swift build -c release --product dexrun
.build/release/dexrun app.apk            # 自前部品モード
.build/release/dexrun classes.dex Lpkg/Main;
```

本物モードを PC で動かすやり方（環境変数 `REALFW`・`SYSROOT` など）は `scripts/home-scripts/realrun.sh` に書いてあります。まとめての試験は `scripts/tmp/regall64.sh` です。

## ブラウザ版デモ（`docs/`）

GitHub Pages で `docs/` を出しています。iPad アプリがしていること（フォルダのファイルを出す・アプリのデータを置く）を、`docs/demo/sw.js`（Service Worker）がブラウザの中で代わりにします。Service Worker が COOP・COEP のヘッダーを付けるので、スレッドあり版も動かせます。

- 付いている試しのアプリ（`docs/demo/files/` の calc・timer など。この作業で書いた小さなアプリ）か、ご自分の APK を選んで動かします。ファイルはブラウザの中（IndexedDB）だけで使われ、送られません。
- APK を動かすための Android 17 のファイルは、AOSP だけから作った物（`docs/demo/android17/`、約 150 MB）がデモに付いていて、最初からそれを使います。Service Worker は、アプリが使う所だけを Range で読みます。
- `tools/android17/` の道具で Google の SDK のイメージから取り出した `android17` フォルダか、`--pack` で作った `android17.zip` を選ぶと、そちらを使うこともできます（スマホのブラウザはフォルダを選べないので zip で）。
- インターネット: 中継なしでは、アプリの HTTP・HTTPS をブラウザの fetch で取りに行きます（`docs/demo/netfetch.js`。CORS を許すサイトだけ。iPhone でも使えます）。ほかのサイトや HTTP 以外の通信は、ブラウザからは生の TCP・TLS が使えないので、手元で中継 `tools/demo-relay/dexvm_relay.py` を動かし、デモの最初の画面で `ws://127.0.0.1:8099` を入れます。DNS・TCP・TLS（証明書の確かめも）は中継がします。くわしくは [tools/demo-relay/README.md](tools/demo-relay/README.md)
- アプリの画面は「画面を最大化」で画面いっぱいにできます。Android の画面の大きさは起動の時に決まるので、あとでログを隠したり最大化したりした時は拡大して見せ、「この広さで起動し直す」でその広さの画面になります
- 使えないもの: アプリの中の WebView（iPad の WKWebView を使う機能）。DexVM 自身のログは日本語だけです
- 一度読んだ Android 17 のファイルの所は、ブラウザの中（Cache Storage）に残し、次からはネットから落としません（デモの最初の画面で消せます）
- 紹介ページとデモの最初の画面は、日本語と English を切り替えられます。デモの画面では、ログの表示を右下（スマホでは上）のボタンで切り替えられます
- デモのページ `docs/demo/run.html` は `tools/mkdemo.py` が `app/DexVMPage.swift` から作り、`docs/demo/run-extra.html`（ブラウザ版だけの足し物）を足します
- Service Worker の試験: `node tests/sw/sw-test.mjs docs/demo/sw.js`（`npm i fake-indexeddb` が要ります）

## ライセンス

DexVM 自身のコードは**未定です**（あとで決めます）。決まるまでは、作者の許可なく再配布・改変できない扱いになります。

`docs/demo/android17/` は AOSP などのオープンソースの物から作ったもので、それぞれのライセンス（Apache 2.0、GPL v2 + Classpath 例外、SIL OFL 1.1 など）に従います。くわしくは `docs/demo/android17/NOTICES/` と [tools/android17-aosp/README.md](tools/android17-aosp/README.md)。

`Sources/CSQLite/` の SQLite はパブリックドメインです。Android は Google LLC の商標です。このプロジェクトは Google とは関係ありません。
