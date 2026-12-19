import sys,re
def norm(p):
    out=[]
    for l in open(p,errors='replace'):
        l=l.rstrip('\n')
        if l.startswith('[mem]') or '[mem]' in l or '時間' in l or 'ms' in l or 'presents' in l: continue
        l=re.sub(r'^@[0-9.]+ ','',l)
        l=re.sub(r'[0-9]+','#',l)
        out.append(l)
    return out
a=set(norm(sys.argv[1])); b=set(norm(sys.argv[2]))
oa=sorted(a-b); ob=sorted(b-a)
print("only old:",len(oa),"only new:",len(ob))
for l in oa[:int(sys.argv[3]) if len(sys.argv)>3 else 8]: print("  -",l[:160])
for l in ob[:int(sys.argv[3]) if len(sys.argv)>3 else 8]: print("  +",l[:160])
