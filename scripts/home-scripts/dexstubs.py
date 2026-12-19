# dexstubs.py OUT.jar IN.jar|IN.dex ...
# 本物の Android の dex から、javac の型合わせ用の .class（中身なし・形だけ）を作る。
# 先に出てきたクラスを使う（BOOTCLASSPATH と同じ）。
import struct, sys, zipfile, io

def uleb(b, i):
    r = s = 0
    while True:
        c = b[i]; i += 1; r |= (c & 0x7f) << s; s += 7
        if c < 128: return r, i

class Dex:
    def __init__(s, b):
        s.b = b
        u = lambda o: struct.unpack_from('<I', b, o)[0]
        sn, so = u(0x38), u(0x3c); tn, to = u(0x40), u(0x44); pn, po = u(0x48), u(0x4c)
        fn, fo = u(0x50), u(0x54); mn, mo = u(0x58), u(0x5c); cn, co = u(0x60), u(0x64)
        s.strs = []
        for k in range(sn):
            off = u(so + 4 * k); _, j = uleb(b, off); e = b.index(0, j)
            s.strs.append(s.mutf8(b[j:e]))
        s.types = [s.strs[u(to + 4 * k)] for k in range(tn)]
        s.protos = []
        for k in range(pn):
            _, ret, par = struct.unpack_from('<III', b, po + 12 * k)
            ps = []
            if par:
                n = u(par); ps = [s.types[struct.unpack_from('<H', b, par + 4 + 2 * x)[0]] for x in range(n)]
            s.protos.append((s.types[ret], ps))
        s.fields = [struct.unpack_from('<HHI', b, fo + 8 * k) for k in range(fn)]
        s.methods = [struct.unpack_from('<HHI', b, mo + 8 * k) for k in range(mn)]
        s.cdefs = [struct.unpack_from('<8I', b, co + 32 * k) for k in range(cn)]

    @staticmethod
    def mutf8(raw):
        out = []; i = 0
        while i < len(raw):
            c = raw[i]
            if c < 0x80: out.append(c); i += 1
            elif c & 0xe0 == 0xc0: out.append(((c & 0x1f) << 6) | (raw[i + 1] & 0x3f)); i += 2
            else: out.append(((c & 0x0f) << 12) | ((raw[i + 1] & 0x3f) << 6) | (raw[i + 2] & 0x3f)); i += 3
        # UTF-16 の並び → 文字列（サロゲートはそのまま組み立てる）
        return ''.join(map(chr, out)).encode('utf-16', 'surrogatepass').decode('utf-16', 'replace') if any(0xd800 <= x < 0xe000 for x in out) else ''.join(map(chr, out))

    def value(s, i):
        b = s.b; h = b[i]; i += 1; t, a = h & 0x1f, h >> 5
        def num(n, signed=False, right=False):
            v = int.from_bytes(b[i:i + n], 'little')
            if signed and n and v >> (8 * n - 1): v -= 1 << (8 * n)
            return v
        if t == 0x1c:  # array
            n, i = uleb(b, i); out = []
            for _ in range(n):
                v, i = s.value(i); out.append(v)
            return out, i
        if t == 0x1d:  # annotation
            v, i = s.annotation(i); return v, i
        if t == 0x1e: return None, i
        if t == 0x1f: return bool(a), i
        n = a + 1
        if t == 0x00: v = ('B', num(n, True))
        elif t == 0x02: v = ('S', num(n, True))
        elif t == 0x03: v = ('C', num(n))
        elif t == 0x04: v = ('I', num(n, True))
        elif t == 0x06: v = ('J', num(n, True))
        elif t == 0x10: v = ('F', struct.unpack('<f', (b'\0' * (4 - n) + b[i:i + n]))[0])
        elif t == 0x11: v = ('D', struct.unpack('<d', (b'\0' * (8 - n) + b[i:i + n]))[0])
        elif t == 0x17: v = ('str', s.strs[num(n)])
        elif t == 0x18: v = ('type', s.types[num(n)])
        else: v = ('other', t)
        return v, i + n

    def annotation(s, i):
        t, i = uleb(s.b, i); n, i = uleb(s.b, i); el = {}
        for _ in range(n):
            nm, i = uleb(s.b, i); v, i = s.value(i); el[s.strs[nm]] = v
        return (s.types[t], el), i

    def annset(s, off):
        out = {}
        if not off: return out
        n = struct.unpack_from('<I', s.b, off)[0]
        for k in range(n):
            ao = struct.unpack_from('<I', s.b, off + 4 + 4 * k)[0]
            (t, el), _ = s.annotation(ao + 1); out[t] = el
        return out

def sigtext(el):
    v = el.get('value') or []
    return ''.join(x[1] for x in v if isinstance(x, tuple))

class CP:
    def __init__(s): s.items = []; s.idx = {}
    def add(s, key, data, wide=False):
        if key in s.idx: return s.idx[key]
        s.items.append(data); n = len(s.items); s.idx[key] = n
        if wide: s.items.append(None)
        return n
    def utf8(s, t):
        e = t.encode('utf-16', 'surrogatepass')  # 変な字も通す
        try: raw = mutf8enc(t)
        except Exception: raw = t.encode('utf-8', 'replace')
        return s.add(('u', t), b'\x01' + struct.pack('>H', len(raw)) + raw)
    def cls(s, name): u = s.utf8(name); return s.add(('c', name), b'\x07' + struct.pack('>H', u))
    def const(s, v):
        k, x = v
        if k in ('B', 'S', 'C', 'I'): return s.add(('i', x), b'\x03' + struct.pack('>i', x))
        if k == 'J': return s.add(('j', x), b'\x05' + struct.pack('>q', x), True)
        if k == 'F': return s.add(('f', struct.pack('>f', x)), b'\x04' + struct.pack('>f', x))
        if k == 'D': return s.add(('d', struct.pack('>d', x)), b'\x06' + struct.pack('>d', x), True)
        if k == 'str': u = s.utf8(x); return s.add(('s', x), b'\x08' + struct.pack('>H', u))
        return None
    def bytes(s): return b''.join(x for x in s.items if x is not None)

def mutf8enc(t):
    out = bytearray()
    for ch in t.encode('utf-16-le', 'surrogatepass').decode('utf-16-le', 'surrogatepass') if False else t:
        c = ord(ch)
        units = [c] if c < 0x10000 else [0xd800 + ((c - 0x10000) >> 10), 0xdc00 + ((c - 0x10000) & 0x3ff)]
        for u in units:
            if 0 < u < 0x80: out.append(u)
            elif u < 0x800: out += bytes([0xc0 | (u >> 6), 0x80 | (u & 0x3f)])
            else: out += bytes([0xe0 | (u >> 12), 0x80 | ((u >> 6) & 0x3f), 0x80 | (u & 0x3f)])
    return bytes(out)

def iname(t): return t[1:-1]

def build(d, cd):
    cidx, acc, sup, ifo, _, anno, data, sval = cd
    b = d.b; name = d.types[cidx]
    cp = CP(); attrs = []
    def attr(nm, payload): return struct.pack('>HI', cp.utf8(nm), len(payload)) + payload
    # 注釈
    cann = {}; fann = {}; mann = {}
    if anno:
        ca, nf, nm_, np_ = struct.unpack_from('<4I', b, anno)
        cann = d.annset(ca); o = anno + 16
        for _ in range(nf):
            fi, ao = struct.unpack_from('<II', b, o); fann[fi] = d.annset(ao); o += 8
        for _ in range(nm_):
            mi, ao = struct.unpack_from('<II', b, o); mann[mi] = d.annset(ao); o += 8
    flags = acc & 0x7631
    inner = []   # (内側, 外側, 名前, 旗)
    ic = cann.get('Ldalvik/annotation/InnerClass;')
    ec = cann.get('Ldalvik/annotation/EnclosingClass;')
    if ic is not None:
        nm = ic.get('name'); fl = ic.get('accessFlags', ('I', 0))[1]
        outer = ec['value'][1] if ec else None
        inner.append((name, outer, nm[1] if isinstance(nm, tuple) else None, fl & 0x761f))
    mc = cann.get('Ldalvik/annotation/MemberClasses;')
    members = [x[1] for x in (mc.get('value') or [])] if mc else []
    this = cp.cls(iname(name)); supi = cp.cls(iname(d.types[sup])) if sup != 0xffffffff else 0
    ifs = []
    if ifo:
        n = struct.unpack_from('<I', b, ifo)[0]
        ifs = [cp.cls(iname(d.types[struct.unpack_from('<H', b, ifo + 4 + 2 * k)[0]])) for k in range(n)]
    fields = []; methods = []
    if data:
        i = data; sf, i = uleb(b, i); inf, i = uleb(b, i); dm, i = uleb(b, i); vm, i = uleb(b, i)
        svals = []
        if sval:
            svals, _ = d.value_array(sval) if hasattr(d, 'value_array') else (None, 0)
        if sval:
            n, j = uleb(b, sval); svals = []
            for _ in range(n):
                v, j = d.value(j); svals.append(v)
        idx = 0
        for k in range(sf + inf):
            diff, i = uleb(b, i); fa, i = uleb(b, i)
            if k == 0 or k == sf: idx = 0
            idx += diff
            if fa & 0x1000 and not (fa & 0x4000): pass
            cls_, typ, nmi = d.fields[idx]
            fat = []
            if k < sf and fa & 0x18 == 0x18 and k < len(svals):
                v = svals[k]
                if isinstance(v, tuple):
                    ci = cp.const(v)
                    if ci: fat.append(attr('ConstantValue', struct.pack('>H', ci)))
            sg = fann.get(idx, {}).get('Ldalvik/annotation/Signature;')
            if sg: fat.append(attr('Signature', struct.pack('>H', cp.utf8(sigtext(sg)))))
            fields.append(struct.pack('>HHHH', fa & 0x50df, cp.utf8(d.strs[nmi]), cp.utf8(d.types[typ]), len(fat)) + b''.join(fat))
        idx = 0
        for k in range(dm + vm):
            diff, i = uleb(b, i); ma, i = uleb(b, i); _, i = uleb(b, i)
            if k == 0 or k == dm: idx = 0
            idx += diff
            cls_, pr, nmi = d.methods[idx]
            ret, ps = d.protos[pr]
            desc = '(' + ''.join(ps) + ')' + ret
            mat = []
            an = mann.get(idx, {})
            th = an.get('Ldalvik/annotation/Throws;')
            if th:
                ex = [cp.cls(iname(x[1])) for x in th.get('value') or []]
                mat.append(attr('Exceptions', struct.pack('>H', len(ex)) + b''.join(struct.pack('>H', x) for x in ex)))
            sg = an.get('Ldalvik/annotation/Signature;')
            if sg: mat.append(attr('Signature', struct.pack('>H', cp.utf8(sigtext(sg)))))
            fl = ma & 0x1dff
            methods.append(struct.pack('>HHHH', fl, cp.utf8(d.strs[nmi]), cp.utf8(desc), len(mat)) + b''.join(mat))
    # InnerClasses: 自分（内側なら）と、中のクラス
    rows = []
    for (inn, out, nm, fl) in inner:
        rows.append(struct.pack('>HHHH', cp.cls(iname(inn)), cp.cls(iname(out)) if out else 0, cp.utf8(nm) if nm else 0, fl))
    for m in members:
        sn = m[len(name) - 1:-1].lstrip('$') if m.startswith(name[:-1] + '$') else None
        rows.append(struct.pack('>HHHH', cp.cls(iname(m)), this, cp.utf8(sn) if sn else 0, 0x0009 | 0x0400 * 0))
    if rows: attrs.append(attr('InnerClasses', struct.pack('>H', len(rows)) + b''.join(rows)))
    sg = cann.get('Ldalvik/annotation/Signature;')
    if sg: attrs.append(attr('Signature', struct.pack('>H', cp.utf8(sigtext(sg)))))
    body = struct.pack('>HHH', flags, this, supi) + struct.pack('>H', len(ifs)) + b''.join(struct.pack('>H', x) for x in ifs)
    body += struct.pack('>H', len(fields)) + b''.join(fields) + struct.pack('>H', len(methods)) + b''.join(methods)
    body += struct.pack('>H', len(attrs)) + b''.join(attrs)
    return iname(name), b'\xca\xfe\xba\xbe\x00\x00\x00\x34' + struct.pack('>H', len(cp.items) + 1) + cp.bytes() + body

def dexes(path):
    raw = open(path, 'rb').read()
    if raw[:2] == b'PK':
        z = zipfile.ZipFile(io.BytesIO(raw)); n = 1
        while True:
            nm = 'classes.dex' if n == 1 else 'classes%d.dex' % n
            if nm not in z.namelist(): break
            yield z.read(nm); n += 1
    else: yield raw

seen = set(); out = zipfile.ZipFile(sys.argv[1], 'w', zipfile.ZIP_DEFLATED); bad = 0
for p in sys.argv[2:]:
    for raw in dexes(p):
        d = Dex(raw)
        for cd in d.cdefs:
            nm = d.types[cd[0]]
            if nm in seen: continue
            seen.add(nm)
            try:
                n, cls = build(d, cd)
                out.writestr(n + '.class', cls)
            except Exception as e:
                bad += 1
                if bad < 10: print('skip', nm, e)
out.close(); print(len(seen), 'classes', bad, 'skipped')
