import sys
def leb(b,i):
    r=s=0
    while True:
        x=b[i];i+=1;r|=(x&0x7f)<<s;s+=7
        if x<0x80:return r,i
def name(b,i):
    n,i=leb(b,i);return b[i:i+n].decode(),i+n
b=open(sys.argv[1],'rb').read();i=8
while i<len(b):
    sid=b[i];i+=1;sz,i=leb(b,i);end=i+sz
    if sid==2:
        n,i=leb(b,i)
        for _ in range(n):
            m,i=name(b,i);f,i=name(b,i);k=b[i];i+=1
            if k==0: _,i=leb(b,i)
            elif k==1: i+=1;fl=b[i];i+=1;_,i=leb(b,i);(fl&1) and leb(b,i)
            elif k==2:
                fl=b[i];i+=1;_,i=leb(b,i)
                if fl&1:_,i=leb(b,i)
            elif k==3: i+=2
            print(m,f,k)
        break
    i=end
