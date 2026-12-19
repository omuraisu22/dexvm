# 包む前の確認: wasm 2 つの import・export を前の版と比べ、DexVMPage.swift が呼ぶ名前とメモリの形も確かめる
# 使い方: checkwasm.py DexVMPage.swift 新dexvm.wasm 新dexvm-mt.wasm 前dexvm.wasm 前dexvm-mt.wasm
import re, sys
sys.path.insert(0, '/home/user/scripts')
from wasmmem import mem
def leb(b,i):
    r=s=0
    while True:
        x=b[i]; i+=1; r|=(x&0x7f)<<s; s+=7
        if x<0x80: return r,i
def info(p):
    b=open(p,'rb').read(); i=8; ex=set(); im=set()
    while i<len(b):
        sid=b[i]; i+=1; n,i=leb(b,i); end=i+n
        if sid==7:
            c,j=leb(b,i)
            for _ in range(c):
                l,j=leb(b,j); nm=b[j:j+l].decode(); j+=l; j+=1; _,j=leb(b,j); ex.add(nm)
        if sid==2:
            c,j=leb(b,i)
            for _ in range(c):
                l,j=leb(b,j); mo=b[j:j+l].decode(); j+=l; l,j=leb(b,j); nm=b[j:j+l].decode(); j+=l
                k=b[j]; j+=1
                if k==0: _,j=leb(b,j)
                elif k==1:
                    j+=1; f=b[j]; j+=1; _,j=leb(b,j)
                    if f&1: _,j=leb(b,j)
                elif k==2:
                    f=b[j]; j+=1; _,j=leb(b,j)
                    if f&1: _,j=leb(b,j)
                elif k==3: j+=2
                im.add(mo+'.'+nm)
        i=end
    return ex, im
page, ns, nm, os_, om = sys.argv[1:6]
src = open(page).read()
ok = True
called = set(re.findall(r'\bx\.([A-Za-z_][A-Za-z0-9_]*)\s*\(', src)) | set(re.findall(r'exports\.([A-Za-z_][A-Za-z0-9_]*)', src))
for new, old, label in ((ns, os_, 'dexvm.wasm'), (nm, om, 'dexvm-mt.wasm')):
    e1, i1 = info(new); e0, i0 = info(old)
    print(f"== {label}: export {len(e1)}（前 {len(e0)}）・import {len(i1)}（前 {len(i0)}）")
    if e0 - e1: print("  前にあって今無い export:", sorted(e0 - e1)); ok = False
    if e1 - e0: print("  新しい export:", sorted(e1 - e0))
    if i1 - i0: print("  新しい import:", sorted(i1 - i0)); ok = False
    if i0 - i1: print("  無くなった import:", sorted(i0 - i1))
    m1, m0 = mem(new), mem(old)
    if m1[3:] != m0[3:]: print("  メモリの形が違う:", m1, "前", m0); ok = False
known = info(os_)[0] | info(om)[0]
called = {n for n in called if n in known or n.startswith('dv_') or n.startswith('wasi_')}
missing_mt = {n for n in called if n not in info(nm)[0] and n not in info(ns)[0]}
print('ページが呼ぶ wasm の名前:', len(called))
if missing_mt: print("ページが呼ぶのにどちらにも無い名前:", sorted(missing_mt)); ok = False
print("OK" if ok else "NG")
sys.exit(0 if ok else 1)
