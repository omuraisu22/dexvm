# fwstubs.jar の InnerClasses を直す: 外側のクラスに書いた「中のクラス」の旗が いつも public static（interface が抜けている）。
# 中のクラス自身の行（正しい旗）で置き換える。 使い方: python3 -I fixinner.py in.jar out.jar
import struct, sys, zipfile

def parse(b):
    n = struct.unpack_from('>H', b, 8)[0]; i = 10; utf = {}; cls = {}; k = 1
    while k < n:
        t = b[i]
        if t == 1:
            l = struct.unpack_from('>H', b, i + 1)[0]; utf[k] = b[i + 3:i + 3 + l].decode('utf-8', 'replace'); i += 3 + l
        elif t == 7: cls[k] = struct.unpack_from('>H', b, i + 1)[0]; i += 3
        elif t in (8, 16, 19, 20): i += 3
        elif t == 15: i += 4
        elif t in (3, 4, 9, 10, 11, 12, 17, 18): i += 5
        elif t in (5, 6): i += 9; k += 1
        else: raise ValueError('tag %d' % t)
        k += 1
    i += 6
    ni = struct.unpack_from('>H', b, i)[0]; i += 2 + 2 * ni
    for _ in range(2):
        nm = struct.unpack_from('>H', b, i)[0]; i += 2
        for _ in range(nm):
            na = struct.unpack_from('>H', b, i + 6)[0]; i += 8
            for _ in range(na): i += 6 + struct.unpack_from('>I', b, i + 2)[0]
    na = struct.unpack_from('>H', b, i)[0]; i += 2
    for _ in range(na):
        an, al = struct.unpack_from('>HI', b, i)
        if utf.get(an) == 'InnerClasses':
            rows = struct.unpack_from('>H', b, i + 6)[0]
            out = []
            for r in range(rows):
                o = i + 8 + 8 * r
                inn, outer, nm, fl = struct.unpack_from('>HHHH', b, o)
                out.append((o + 6, utf.get(cls.get(inn)), utf.get(cls.get(outer)) if outer else None, fl))
            return out
        i += 6 + al
    return []

src = zipfile.ZipFile(sys.argv[1]); names = src.namelist()
own = {}; data = {}
for n in names:
    if not n.endswith('.class'): continue
    b = src.read(n); data[n] = b
    me = n[:-6]
    try:
        for (_, inn, outer, fl) in parse(b):
            if inn == me: own[me] = fl
    except Exception as e: pass
dst = zipfile.ZipFile(sys.argv[2], 'w', zipfile.ZIP_DEFLATED); fixed = 0
for n in names:
    b = data.get(n)
    if b is None: dst.writestr(src.getinfo(n), src.read(n)); continue
    me = n[:-6]
    try: rows = parse(b)
    except Exception: rows = []
    ba = None
    for (off, inn, outer, fl) in rows:
        nf = fl | (own.get(inn, 0) & 0x6600)   # 旗の「interface・abstract・annotation・enum」だけ足す（見える範囲は変えない）
        if inn != me and nf != fl:
            if ba is None: ba = bytearray(b)
            struct.pack_into('>H', ba, off, nf); fixed += 1
    dst.writestr(n, bytes(ba) if ba is not None else b)
dst.close(); print('fixed rows', fixed)
