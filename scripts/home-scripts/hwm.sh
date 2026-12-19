#!/bin/bash
# DEXRUN として使う: dexrun を動かし、最大の RSS を最後に書く
B=${REALBIN:-/home/user/work/dexvm/.build/release/dexrun}
"$B" "$@" & P=$!
H=0
while kill -0 $P 2>/dev/null; do
  h=$(awk '/VmHWM/{print $2}' /proc/$P/status 2>/dev/null); [ -n "$h" ] && H=$h
  sleep 0.5
done
wait $P; r=$?
echo "HWM ${H} KB"
exit $r
