# DexVM

[日本語](README.md) | **English**

DexVM is a homemade runtime for running Android apps (APKs) inside a Swift Playgrounds app on iPad.
You can also try it in your browser: **https://omuraisu22.github.io/dexvm/**

## What it can do (current state)

- Runs an APK's `classes.dex` on an interpreter written in Swift (Swift → wasm; single-thread `dexvm.wasm` and threaded `dexvm-mt.wasm`)
- A JIT that turns frequently used Java methods into wasm (stage 1)
- **Real mode:** loads the real Android 17 `framework.jar` and friends unchanged, while the system services (ActivityManager, ActivityTaskManager, PackageManager, WindowManager, …) are re-implemented in Java in `sysjar/`
- **Own-parts mode (older):** runs on DexVM's own Android parts in `framework/` (for small apps that don't need real device files)
- Draws the screen on a canvas; supports touch, keyboard, sound, video (WebCodecs) and saving files
- Native libraries (`.so`): ARM64 CPU emulation (incl. NEON), ELF loading, a bionic replacement, a JNI bridge and an ARM64 → wasm JIT
- On a real iPad, the NewPipe video app works from search through video playback

It is still experimental, and many apps do not run. Apps that depend on Google Play services do not work.

## Folders

| Path | Contents |
|---|---|
| `Package.swift`, `Sources/DexVM/` | DexVM itself (Swift). `Native/` handles `.so` (ARM64) |
| `Sources/ArmSIMD/` | NEON (AdvSIMD) instructions |
| `Sources/dexwasm/` | The wasm entry points (functions called from the page) |
| `Sources/dexrun/` | A command for trying DexVM on a PC (Linux / macOS) |
| `Sources/CThreads/` | pthread glue for the threaded wasm |
| `Sources/CSQLite/` | SQLite 3.54.1 (public domain, bundled as is) |
| `sysjar/` | System services for real mode (Java) → `dexvm-sys.jar` |
| `framework/` | Android parts for own-parts mode (Java) → `dexvm-framework.jar` |
| `web/` | The page (JS) that runs inside WKWebView. `tools/mkpage.py` embeds it into `app/DexVMPage.swift` |
| `app/` | The Swift Playgrounds app side (files to put in My App) |
| `docs/` | The GitHub Pages site (intro page and the browser demo `docs/demo/`) |
| `docs/demo/android17/` | Android 17 files bundled with the demo (built only from AOSP; licenses in `NOTICES/` inside) |
| `tests/` | Sources of small test apps, Java and C (built APKs are not included) |
| `tools/`, `scripts/` | Tools for assembling the page, checking wasm and testing |

Comments and log messages in the code are in Japanese.

## Building

### What you need separately (not in this repository)

- **Swift 6.1** and two wasm SDKs: `6.1-RELEASE-wasm32-unknown-wasi` and `6.1-RELEASE-wasm32-unknown-wasip1-threads` (distributed on swift.org)
- **Java (javac 8 or later)**, the Android SDK's **`android.jar` (API 34)** and **`r8.jar` (d8)** … for building `sysjar`, `framework` and the test apps. The test apps also need `aapt2` and clang (aarch64)
- **`fwstubs.jar`** … a types-only jar matching real mode's hidden APIs. Make it from the device dex with `scripts/home-scripts/dexstubs.py`
- **Android 17 device files** (the `android17/` folder used by real mode) … these are Google's copyrighted files, so they are not in this repository.
  `tools/android17/fetch_android17.py` downloads Google's Android SDK emulator system image (`system-images;android-37.0;google_apis;x86_64`) from dl.google.com, extracts the 1418 files needed (52 boot class path jars, `framework-res.apk`, fonts, CA certificates, time zones, …) and checks them by sha256. See [tools/android17/README.md](tools/android17/README.md).
  - There is also a tool that builds them only from open-source parts: `tools/android17-aosp/build_aosp_android17.py` (from Robolectric's android-all 17, AOSP libcore and more; this is what the browser demo bundles). See [tools/android17-aosp/README.md](tools/android17-aosp/README.md).

`/home/user/...` in the scripts is where they were written. Change it to fit your environment (tool locations are set by `T=` at the top of each `build.sh`).

### wasm (for iPad and the browser)

```sh
# threaded build
swift build -c release --swift-sdk 6.1-RELEASE-wasm32-unknown-wasip1-threads --product dexwasm \
  -Xswiftc -DDEXVM_THREADS -Xlinker --max-memory=4294967296
# single-thread build
swift build -c release --swift-sdk 6.1-RELEASE-wasm32-unknown-wasi --product dexwasm
# strip debug info into dexvm-mt.wasm / dexvm.wasm
python3 scripts/home-scripts/wasmstrip.py .build/wasm32-unknown-wasip1-threads/release/dexwasm.wasm dexvm-mt.wasm
python3 scripts/home-scripts/wasmstrip.py .build/wasm32-unknown-wasi/release/dexwasm.wasm dexvm.wasm
```

An example that builds everything is in `scripts/tmp/bw64.sh`.

### dexvm-sys.jar and dexvm-framework.jar

```sh
sysjar/build.sh      # → sysjar/out/dexvm-sys.jar (uses android.jar, fwstubs.jar and r8.jar)
framework/build.sh   # → framework/out/dexvm-framework.jar
```

### The page

After editing `web/`, regenerate `app/DexVMPage.swift` with `python3 tools/mkpage.py` (don't edit `DexVMPage.swift` by hand).
Then copy the page to the browser demo's `docs/demo/run.html` with `python3 tools/mkdemo.py`.

### iPad app

1. In Swift Playgrounds, make a new app (My App) and add all the Swift files in `app/`
2. In the Files app, put `dexvm.wasm`, `dexvm-mt.wasm`, `dexvm-sys.jar`, the `android17/` folder for real mode (same layout as the device) and the APKs you want to run into a DexVM folder
3. In the app, pick the folder, pick an APK and tap Run (use "Run with JIT" to run `.so` faster)

### Trying it on a PC

```sh
swift build -c release --product dexrun
.build/release/dexrun app.apk            # own-parts mode
.build/release/dexrun classes.dex Lpkg/Main;
```

How to run real mode on a PC (environment variables `REALFW`, `SYSROOT`, …) is in `scripts/home-scripts/realrun.sh`. The full test run is `scripts/tmp/regall64.sh`.

## Browser demo (`docs/`)

GitHub Pages serves `docs/`. What the iPad app does (serving files from the folder, storing app data) is done inside the browser by `docs/demo/sw.js` (a Service Worker). The Service Worker adds COOP and COEP headers, so the threaded build runs too.

- Run one of the bundled sample apps (calc, timer, … in `docs/demo/files/`; small apps written for this project) or your own APK. Files are used only inside the browser (IndexedDB) and are never uploaded.
- The Android 17 files needed to run APKs come with the demo, built only from AOSP (`docs/demo/android17/`, about 150 MB), and are used by default. The Service Worker reads only the parts an app uses, with Range requests.
- You can also choose an `android17` folder extracted from Google's SDK image with `tools/android17/`, or an `android17.zip` made with `--pack` (phone browsers cannot pick folders, so use the zip).
- Internet: without the relay, apps' HTTP/HTTPS goes through the browser's fetch (`docs/demo/netfetch.js`; CORS-enabled sites only; works on iPhone too). For other sites and non-HTTP traffic, browsers cannot open raw TCP/TLS, so run the relay `tools/demo-relay/dexvm_relay.py` on your side and enter `ws://127.0.0.1:8099` on the demo's start page. The relay does DNS, TCP and TLS (including certificate checks). See [tools/demo-relay/README.md](tools/demo-relay/README.md)
- "Maximize" makes the app screen fill the window. Android's screen size is fixed when the app starts, so when you later hide the log or maximize, the screen is scaled up, and "Restart at this size" restarts the app at the new size
- Not available: WebView inside apps (the iPad app uses iPad's WKWebView). DexVM's own log is Japanese only
- Parts of the Android 17 files that were read once are kept in the browser (Cache Storage), so later starts don't download them again (you can delete them on the demo's start page)
- The intro page and the demo's start page switch between Japanese and English. On the demo screen, a button at the bottom right (at the top on phones) shows or hides the log
- `docs/demo/run.html` is made by `tools/mkdemo.py` from `app/DexVMPage.swift`, adding `docs/demo/run-extra.html` (browser-only extras)
- Service Worker test: `node tests/sw/sw-test.mjs docs/demo/sw.js` (needs `npm i fake-indexeddb`)

## License

DexVM's own code: **not decided yet** (to be decided later). Until then, it may not be redistributed or modified without the author's permission.

`docs/demo/android17/` is built from AOSP and other open-source parts and follows their licenses (Apache 2.0, GPLv2 + Classpath Exception, SIL OFL 1.1 and others). See `docs/demo/android17/NOTICES/` and [tools/android17-aosp/README.md](tools/android17-aosp/README.md).

The SQLite in `Sources/CSQLite/` is public domain. Android is a trademark of Google LLC. This project is not affiliated with Google.
