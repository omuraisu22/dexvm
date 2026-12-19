#!/bin/bash
# 既定の答えを作り直す（係の extends を一度 Stub に戻して作り、また付ける）
set -e
cd /home/user/work/dexvm/sysjar
python3 -I - <<'PY'
import re,os
d='src/dexvm/sys/defaults'
for f in sorted(os.listdir(d)):
    simple=f[:-len('Defaults.java')]
    body=open(os.path.join(d,f)).read()
    stub=re.search(r'extends (\S+) \{',body).group(1)
    short='.'.join(stub.split('.')[-2:])
    if simple=='WindowManagerServiceSession':
        p='src/dexvm/sys/WindowManagerService.java'; s=open(p).read()
        s=s.replace('class Session extends WindowManagerServiceSessionDefaults','class Session extends IWindowSession.Stub',1)
    else:
        p='src/dexvm/sys/%s.java'%simple; s=open(p).read()
        s=s.replace('extends %sDefaults'%simple,'extends %s'%short,1)
    open(p,'w').write(s)
PY
rm -rf /tmp/defaults.prev; mv src/dexvm/sys/defaults /tmp/defaults.prev
bash build.sh 2>&1 | grep error || true
python3 -I /home/user/scripts/gendef/gendef.py out/classes:/home/user/tools/fwstubs.jar:/home/user/tools/fwstubs-conn.jar out/classes src | tail -1
python3 -I /home/user/scripts/gendef/apply.py .
bash build.sh 2>&1 | grep error || true
