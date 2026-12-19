#!/bin/bash
# 試験用の APK を作る: bash build.sh calc → calc/out/calc.apk
set -e
T=/home/user/tools
APP=$1
cd "$(dirname "$0")/$APP"
rm -rf out && mkdir -p out/res out/gen out/classes
$T/aapt2/aapt2 compile --dir res -o out/res/
$T/aapt2/aapt2 link -o out/base.apk -I $T/android-34/android.jar --manifest AndroidManifest.xml --java out/gen out/res/*.flat
javac --release 8 -encoding UTF-8 -cp $T/android-34/android.jar -d out/classes $(find src out/gen -name '*.java') 2>&1 | grep -v "warning\|Picked" || true
java -cp $T/r8.jar com.android.tools.r8.D8 --min-api 26 --lib $T/android-34/android.jar --output out $(find out/classes -name '*.class') 2>&1 | grep -v Picked || true
cp out/base.apk out/$APP.apk
(cd out && zip -q $APP.apk classes.dex)
# jni/*.c があれば ARM64 の .so を作って lib/arm64-v8a に入れる（NDK なし・libc は DexVM が答える）
if ls jni/*.c >/dev/null 2>&1; then
  mkdir -p out/lib/arm64-v8a
  for c in jni/*.c; do
    n=$(basename "$c" .c)
    F=""; [ -f jni/$n.flags ] && F=$(cat jni/$n.flags)
    clang $F --target=aarch64-linux-android26 -ffreestanding -O2 -fPIC -shared -nostdlib -fno-stack-protector \
      -Wl,--unresolved-symbols=ignore-all -Wl,-soname,lib$n.so -o out/lib/arm64-v8a/lib$n.so "$c"
  done
  (cd out && zip -q -0 $APP.apk lib/arm64-v8a/*.so)
fi
ls -la out/$APP.apk
