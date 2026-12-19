cd /home/user/work/dexvm
export PATH=/opt/swift/usr/bin:$PATH
J=$PWD/sysjar/out/dexvm-sys.jar; D=/home/user/dexrun-64
for a in tests/apk/regextest/out/regextest.apk tests/apk/regex2/out/regex2.apk tests/apk/persisttest/out/persisttest.apk /tmp/svsign/svctest.apk tests/apk/nativetest/out/nativetest.apk; do
  SYSJAR=$J DEXRUN=$D RWAIT=30 TAILN=0 bash /home/user/scripts/realrun.sh $a 200 > /dev/null 2>&1
  echo "== dexrun $a $?"
done
export FAKEWV=1 FAKEMEDIA=1 SYSJAR=$J REALMT=$PWD/web/realmt.js
W=/home/user/w64/mt-full.wasm
for t in svc3b permtest rawsys syscalls cryptotest tlstrust wvtest wvcount wvbridge ssleng sttest nativetest neontest hdrtest; do
  timeout 200 node /home/user/mtnode/main.cjs $W tests/apk/$t/out/$t.apk /home/user/run/f64-$t 40 800x1088@320 > /tmp/f64-$t.out 2>&1; echo "== $t $?"
done
echo ALLDONE
