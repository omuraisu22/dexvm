#!/bin/bash
# androidx（AppCompat など）を使う試験用の APK を作る（Gradle の代わり）: bash build-androidx.sh compat → compat/out/compat.apk
# 部品集は /home/user/tools/androidx（mvn-resolve.py で集めた aar・jar）
set -e
shopt -s nullglob
T=/home/user/tools
X=${X:-$T/mat/deps}
APP=$1
cd "$(dirname "$0")/$APP"
rm -rf out && mkdir -p out/res out/gen out/classes out/aar out/libres
CP=$T/android-34/android.jar
JARS=""
PKGS=""
for f in $X/*.aar $X/*.jar; do
  n=$(basename $f); n=${n%.*}
  if [[ $f == *.aar ]]; then
    mkdir -p out/aar/$n && (cd out/aar/$n && unzip -qo $f)
    [ -f out/aar/$n/classes.jar ] && JARS="$JARS out/aar/$n/classes.jar"
    if [ -d out/aar/$n/res ] && [ -n "$(ls out/aar/$n/res)" ]; then
      $T/aapt2/aapt2 compile --dir out/aar/$n/res -o out/libres/$n.zip
      p=$(sed -n 's/.*package="\([^"]*\)".*/\1/p' out/aar/$n/AndroidManifest.xml | head -1)
      PKGS="$PKGS:$p"
      LIBRES="$LIBRES -R out/libres/$n.zip"
    fi
  else
    JARS="$JARS $f"
  fi
done
$T/aapt2/aapt2 compile --dir res -o out/res/
$T/aapt2/aapt2 link -o out/base.apk -I $CP --manifest AndroidManifest.xml --java out/gen --auto-add-overlay \
  ${PKGS:+--extra-packages ${PKGS#:}} $LIBRES out/res/*.flat
CPJ=$(echo $JARS | tr ' ' ':')
javac --release 8 -encoding UTF-8 -cp $CP:$CPJ -d out/classes $(find src out/gen -name '*.java') 2>&1 | grep -v "warning\|Picked\|^Note" || true
java -cp $T/r8.jar com.android.tools.r8.D8 --release --min-api 26 --lib $CP --output out $JARS $(find out/classes -name '*.class') 2>&1 | grep -v "Picked\|Warning\|warning" | head -5 || true
cp out/base.apk out/$APP.apk
(cd out && zip -q $APP.apk classes*.dex)
ls -la out/$APP.apk out/classes*.dex
