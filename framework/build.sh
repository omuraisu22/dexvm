#!/bin/bash
# DexVM の自前 Android 部品（Java）→ framework/out/dexvm-framework.jar（中身は classes.dex）
set -e
cd "$(dirname "$0")"
T=/home/user/tools
rm -rf out/classes out/classes.dex out/dexvm-framework.jar
mkdir -p out/classes
# androidx（FragmentActivity など）はアプリの中の本物を使う。ここでは型合わせのためだけに読む（中身は入れない）
CP=$T/android-34/android.jar
mkdir -p out/compileonly
for f in $T/mat/deps/*.aar $T/mat/deps/*.jar; do
  n=out/compileonly/$(basename "$f" | sed 's/\.aar$//; s/\.jar$//').jar
  case "$f" in
    *.aar) [ -f "$n" ] || unzip -p "$f" classes.jar > "$n" ;;
    *) cp -f "$f" "$n" ;;
  esac
  [ -s "$n" ] && CP=$CP:$n
done
# java.* の差し替え（Executors など）も書けるように、android.jar を土台（bootclasspath）にして Java 8 の形で作る
mkdir -p out/stub
javac -nowarn -source 8 -target 8 -bootclasspath $T/android-34/android.jar -d out/stub stub/java/lang/invoke/LambdaMetafactory.java
javac -nowarn -encoding UTF-8 -source 8 -target 8 -bootclasspath out/stub:$CP -d out/classes $(find src -name '*.java')
# dexvm/ListBase は書き方合わせ用（実行時は Swift のものを使う）
for c in android/content/res/Resources dexvm/ListBase android/widget/ImageView android/graphics/Paint android/graphics/Canvas android/graphics/Bitmap android/graphics/Path; do
  rm -f out/classes/$c.class
done
java -cp $T/r8.jar com.android.tools.r8.D8 --min-api 26 --lib $T/android-34/android.jar $(for j in ${CP//:/ }; do [ $j = $T/android-34/android.jar ] || echo --classpath $j; done) --output out $(find out/classes -name '*.class')
(cd out && rm -f dexvm-framework.jar && zip -q dexvm-framework.jar classes.dex)
ls -la out/dexvm-framework.jar
