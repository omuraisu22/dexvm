# AOSP 版 android17（ブラウザ版デモに同梱する物）

日本語 | [English](#english)

`docs/demo/android17/` は、オープンソースの物だけから `build_aosp_android17.py` で作った、DexVM の本物モード用のファイルです。
Google の SDK のイメージから取り出した物（`tools/android17/`）とは別物で、配り直してよいライセンスの物だけでできています。
デモで試しのアプリが **起動する** ことを目当てにした最小限の一式です。iPad で普通に使うときは、`tools/android17/` の方を使ってください。

| 中身 | 出どころ | ライセンス |
|---|---|---|
| framework.jar ほか framework 側の jar 46 個、framework-res.apk の資源、ICU のデータ（icudt78l.dat）、タイムゾーン | [Robolectric android-all 17-robolectric-16653203](https://repo1.maven.org/maven2/org/robolectric/android-all/17-robolectric-16653203/)（AOSP のソースから作った Android 17 / API 37） | Apache 2.0（中の一部は各部品のライセンス。NOTICES を見てください） |
| core-oj.jar・core-libart.jar | AOSP の [libcore](https://android.googlesource.com/platform/libcore/+/refs/tags/android-17.0.0_r1)（android-17.0.0_r1）をこの道具でコンパイル | GPL v2 ＋ Classpath 例外（OpenJDK 由来の部分）、Apache 2.0 ほか（libcore の NOTICE・LICENSE） |
| bouncycastle.jar | AOSP の [external/bouncycastle](https://android.googlesource.com/platform/external/bouncycastle/+/refs/tags/android-17.0.0_r1)（android-17.0.0_r1）をこの道具でコンパイル | MIT 風の Bouncy Castle ライセンス（NOTICE） |
| system/etc/compatconfig/*.xml（アプリの互換の設定） | AOSP の frameworks/base（android-17.0.0_r1）のソースの `@ChangeId` から `compat_from_aosp.py` で作る（端末の物と同じ中身になることを確かめた） | Apache 2.0 |
| Roboto-Regular.ttf | AOSP の external/roboto-fonts | Apache 2.0 / SIL OFL 1.1 |
| NotoSansCJK-Regular.ttc | AOSP の external/noto-fonts | SIL OFL 1.1 |
| Virtual.kcm | AOSP の frameworks/base | Apache 2.0 |
| fonts.xml・font_fallback.xml・bootclasspath.txt | DexVM 用に書いた物 | DexVM と同じ |

- dex への変換は d8（Google の r8.jar）で行い、jar の分け方は Android 17 の端末と同じにしてあります（`jarmap.tsv.gz`）。
- libcore の GPL v2 ＋ Classpath 例外の部分のソースは、上のリンク（AOSP の android-17.0.0_r1）で手に入ります。
- 入っていない物: apache-xml・voip-common（Robolectric に無いため）、CA 証明書、ほとんどのフォント。インターネットはブラウザ版では使えないので、証明書は入れていません。
- Robolectric の版はパソコンで試験するために作られた物なので、端末の物と少し違う所があります。

作り直し方（JDK 21 とネットが要ります。初めては 10 分ほど、2 回目からは落とした物を使い回して 2 分ほど）:

```sh
python3 tools/android17-aosp/build_aosp_android17.py --out docs/demo/android17
```

## English

`docs/demo/android17/` holds Android 17 files for DexVM's real mode, built by `build_aosp_android17.py` only from redistributable open-source parts, so the browser demo can boot the sample apps. The framework classes, framework-res resources, ICU data and tzdata come from Robolectric's android-all 17 (Apache 2.0, built from AOSP source); core-oj/core-libart are compiled here from AOSP libcore android-17.0.0_r1 (GPLv2 + Classpath Exception and others — sources at the AOSP link above); bouncycastle.jar is compiled from AOSP external/bouncycastle; the compat-change config (`system/etc/compatconfig/`) is generated from the `@ChangeId` annotations in AOSP frameworks/base by `compat_from_aosp.py`; fonts are AOSP's Roboto (Apache 2.0/OFL) and Noto Sans CJK (OFL). License texts are in `docs/demo/android17/NOTICES/`. It is a minimal set aimed at booting the demo; for the iPad app use `tools/android17/` instead.
