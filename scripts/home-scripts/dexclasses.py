import sys,struct,zipfile,io
sys.argv=[sys.argv[0]]+sys.argv[1:]
src=open('/home/user/scripts/dexstubs.py').read().split("seen = set(); out")[0]
exec(src)
import sys as _s
for p in _s.argv[1:]:
    for raw in dexes(p):
        d=Dex(raw)
        for cd in d.cdefs:
            n=d.types[cd[0]]; cnt=0
            if cd[6]:
                i=cd[6]; a,i=uleb(raw,i); b_,i=uleb(raw,i); c,i=uleb(raw,i); e,i=uleb(raw,i); cnt=c+e
            print(n,cnt)
