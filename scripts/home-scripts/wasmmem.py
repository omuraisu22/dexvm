import sys
def leb(b,i):
    r=s=0
    while True:
        x=b[i]; i+=1; r|=(x&0x7f)<<s; s+=7
        if x<0x80: return r,i
def mem(path):
    b=open(path,'rb').read(); i=8
    while i<len(b):
        sid=b[i]; i+=1; n,i=leb(b,i); end=i+n
        if sid==2:
            c,j=leb(b,i)
            for _ in range(c):
                l,j=leb(b,j); mod=b[j:j+l].decode(); j+=l
                l,j=leb(b,j); nm=b[j:j+l].decode(); j+=l
                k=b[j]; j+=1
                if k==0: _,j=leb(b,j)
                elif k==1: j+=1; f=b[j]; j+=1; _,j=leb(b,j); 
                elif k==1 or k==3: j+=2
                if k==2:
                    f=b[j]; j+=1; mn,j=leb(b,j); mx=None
                    if f&1: mx,j=leb(b,j)
                    return ('import',mod,nm,mn,mx,bool(f&2))
                if k==1:
                    if f&1: _,j=leb(b,j)
                if k==3: pass
        if sid==5:
            c,j=leb(b,i); f=b[j]; j+=1; mn,j=leb(b,j); mx=None
            if f&1: mx,j=leb(b,j)
            return ('own',None,None,mn,mx,bool(f&2))
        i=end
if __name__ == "__main__":
    for p in sys.argv[1:]: print(p, mem(p))
