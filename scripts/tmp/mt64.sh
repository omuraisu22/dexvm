cd /home/user/work/dexvm
export FAKEWV=1 FAKEMEDIA=1 SYSJAR=$PWD/sysjar/out/dexvm-sys.jar REALMT=$PWD/web/realmt.js
W=/home/user/w64/mt-full.wasm
TAPS="30,80,600;33,80,640;36,80,680" timeout 300 node /home/user/mtnode/main.cjs $W /home/user/exo38/exo.apk /home/user/run/mt64-exo 120 800x1088@320 > /tmp/mt64-exo.out 2>&1; echo "== exo $?"
timeout 250 node /home/user/mtnode/main.cjs $W /home/user/dl/newpipe/np.apk /home/user/run/mt64-np 90 800x1088@320 > /tmp/mt64-np.out 2>&1; echo "== np $?"
