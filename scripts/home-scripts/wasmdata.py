import sys
def leb(b, p):
    r = 0; s = 0
    while True:
        x = b[p]; p += 1; r |= (x & 0x7f) << s; s += 7
        if x < 0x80: return r, p
for f in sys.argv[1:]:
    b = open(f, 'rb').read(); p = 8; tot = 0; segs = []
    while p < len(b):
        sid = b[p]; p += 1; n, p = leb(b, p); end = p + n
        if sid == 0:
            nl, q = leb(b, p); name = b[q:q+nl].decode(errors='replace')
            if name == 'linking':
                q += nl; ver, q = leb(b, q)
                while q < end:
                    st, q = leb(b, q); sl, q = leb(b, q)
                    if st == 5:  # segment info
                        c, r = leb(b, q)
                        for k in range(c):
                            l, r = leb(b, r); nm = b[r:r+l].decode(errors='replace'); r += l
                            al, r = leb(b, r); fl, r = leb(b, r); segs.append(nm)
                    q += sl
        if sid == 11:
            c, q = leb(b, p)
            sizes = []
            for k in range(c):
                fl, q = leb(b, q)
                if fl == 0:
                    # init expr
                    while b[q] != 0x0b: q += 1
                    q += 1
                elif fl == 2:
                    _, q = leb(b, q)
                    while b[q] != 0x0b: q += 1
                    q += 1
                sz, q = leb(b, q); sizes.append(sz); q += sz
            tot = sum(sizes)
            big = sorted(zip(sizes, range(len(sizes))), reverse=True)[:3]
            print(f, 'data', tot, [(s, segs[i] if i < len(segs) else i) for s, i in big])
        p = end
