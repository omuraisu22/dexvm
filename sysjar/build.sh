#!/bin/bash
# 本物の framework.jar で動かすときの DexVM の部品（Java）→ sysjar/out/dexvm-sys.jar
# 本物の隠し API に合わせるため、型合わせは /home/user/tools/fwstubs.jar（scratchpad/tools/dexstubs.py で本物の dex から作る）
set -e
cd "$(dirname "$0")"
T=/home/user/tools
rm -rf out/classes; mkdir -p out/classes
javac -nowarn -encoding UTF-8 -source 8 -target 8 -bootclasspath $T/fwstubs.jar:$T/fwstubs-conn.jar -d out/classes $(find src -name '*.java') 2>&1 | grep -v "^Picked up\|^warning: \[options\]\|^1 warning" || true
java -cp $T/r8.jar com.android.tools.r8.D8 --min-api 26 --lib $T/android-34/android.jar --output out $(find out/classes -name '*.class') 2>&1 | grep -v "^Picked up" || true
(cd out && rm -f dexvm-sys.jar && zip -q dexvm-sys.jar classes.dex)
ls -la out/dexvm-sys.jar
