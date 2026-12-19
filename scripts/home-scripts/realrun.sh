#!/bin/bash
# realrun.sh APK [timeout_s] — dexrun 本物モードで APK を起動（Linux での試験用）
APK=$1; T=${2:-60}
R=/home/user/android17; W=${SYSJAR:-/mnt/project-files/dexvm/step38e/ipad/dexvm-sys.jar}
D=/home/user/run/$(basename $APK .apk); mkdir -p $D
unzip -p $W classes.dex > $D/sys.dex
LIB=$(sed "s#^#$R#" /home/user/bootclasspath.txt | paste -sd:)
PKG=$(/home/user/tools/build-tools/aapt2 dump packagename $APK 2>/dev/null)
export REALFW=1 LIBDEX=$LIB APP_PKG=$PKG APP_APK=/data/app/$PKG/base.apk APP_FILE=$APK SYSROOT=/home/user/images GFXLAST=$D/gfx.txt RWAIT=${RWAIT:-2}
timeout $T ${DEXRUN:-/home/user/work/dexvm/.build/release/dexrun} $D/sys.dex "Landroid/app/ActivityThread;" > $D/log.txt 2>&1
echo "exit=$?"; tail -${TAILN:-15} $D/log.txt
