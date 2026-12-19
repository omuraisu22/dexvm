import sys
b=open(sys.argv[1],'rb').read(); i=8
def leb(i):
    r=s=0
    while True:
        c=b[i]; i+=1; r|=(c&0x7f)<<s; s+=7
        if c<128: return r,i
while i<len(b):
    t=b[i]; i+=1; n,i=leb(i); name=''
    if t==0:
        l,j=leb(i); name=b[j:j+l].decode()
    print(t,name,n); i+=n
