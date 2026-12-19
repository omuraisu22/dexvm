# wasmstrip.py IN OUT — .debug_* などの custom セクションを捨てる（name は残す）
import sys
b=open(sys.argv[1],'rb').read(); out=bytearray(b[:8]); i=8
def leb(i):
    r=s=0
    while True:
        c=b[i]; i+=1; r|=(c&0x7f)<<s; s+=7
        if c<128: return r,i
while i<len(b):
    st=i; t=b[i]; i+=1; n,i=leb(i); end=i+n
    keep=True
    if t==0:
        l,j=leb(i); name=b[j:j+l].decode()
        keep = name=='name' or name.startswith('target_features')
    if keep: out+=b[st:end]
    i=end
open(sys.argv[2],'wb').write(out)
