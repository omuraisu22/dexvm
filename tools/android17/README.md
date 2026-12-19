# android17/ を用意する道具

DexVM の本物モードは、Android 17 の本物の `framework.jar` などを使います。これは Google の著作物で、このリポジトリには入れていません。
`fetch_android17.py` が、Google が Android SDK で配っているエミュレータ用のシステムイメージを落として、要るファイルだけを取り出します。

- イメージ: `system-images;android-37.0;google_apis;x86_64`（`x86_64-37.0_r08.zip`、2,143,899,425 バイト、sha1 `a266cfbc…`）
  - 落とす場所は、dl.google.com の SDK の一覧（`sys-img2-*.xml`）から毎回調べます
  - Android SDK の利用条件（Android SDK License Agreement）で配られている物です。取り出した物を配り直さないでください
- 取り出す物: `/system` の `etc`・`fonts`・`framework`・`usr` と、各 APEX の `etc`・`javalib`（1418 個・約 330 MB）
  - 全部 `files.txt` の sha256 と比べて、DexVM で確かめた物と同じ中身かを確かめます
- `bootclasspath.txt`: DexVM が読み込む Java のライブラリの順（DexVM 用に作った一覧）。先頭の `dexvm-sys.jar` は DexVM のフォルダに置く物（`sysjar/build.sh` で作る）。同じクラスは先に読んだライブラリの物が使われます

## 使い方

```sh
# Linux（Debian / Ubuntu）
sudo apt install e2fsprogs erofs-utils
# macOS
brew install e2fsprogs erofs-utils   # debugfs は $(brew --prefix e2fsprogs)/sbin にあるので PATH に足す

python3 tools/android17/fetch_android17.py            # 落とすところから（約 2.1 GB）
python3 tools/android17/fetch_android17.py --zip x86_64-37.0_r08.zip   # 落としてある zip を使う
python3 tools/android17/fetch_android17.py --pack     # android17.zip にもまとめる（ブラウザ版デモにスマホから渡す時）
```

できた `android17/` フォルダを、iPad の DexVM のフォルダ（`dexvm.wasm` と同じ所）に置きます。ブラウザ版デモでは、そのフォルダか android17.zip を「Android 17 のファイル」の所で選びます。
作業には空きが 15 GB ほど要ります（作業フォルダ `android17-work/` は終わったら消してかまいません）。root もループマウントも要りません。Windows は WSL の中で動かしてください。
