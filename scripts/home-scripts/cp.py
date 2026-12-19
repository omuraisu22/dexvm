import sys
def varint(b,i):
    r=s=0
    while True:
        c=b[i]; i+=1; r|=(c&0x7f)<<s; s+=7
        if c<128: return r,i
def msg(b):
    i=0;out=[]
    while i<len(b):
        k,i=varint(b,i); f,t=k>>3,k&7
        if t==0: v,i=varint(b,i)
        elif t==2: l,i=varint(b,i); v=b[i:i+l]; i+=l
        else: raise Exception(t)
        out.append((f,v))
    return out
for p in sys.argv[1:]:
    for f,j in msg(open(p,'rb').read()):
        d=dict(msg(j)); print(d[1].decode(), d.get(2,0))
