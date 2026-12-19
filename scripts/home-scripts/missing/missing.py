# dexvm.sys の「本物の係の代わり」で、まだ書いていない（abstract のままの）メソッドを並べる（javap を使う）
import subprocess, sys, re, os
CP = sys.argv[1]
OUT = sys.argv[2]
def javap(names):
    r = subprocess.run(["javap", "-cp", CP, "-s", "-p"] + names, capture_output=True, text=True)
    return r.stdout
cache = {}
def info(name):
    if name in cache: return cache[name]
    t = javap([name])
    head = None; meths = []; last = None
    for line in t.split("\n"):
        m = re.match(r'^(?:public |abstract |final |private |protected |static )*(?:class|interface) (\S+)(?: extends ([^{]+?))?(?: implements ([^{]+))? ?\{', line)
        if m and head is None:
            ext = m.group(2); imp = m.group(3)
            if line.find(" interface ") >= 0 or line.startswith("interface") or " interface " in " " + line:
                head = ("i", [x.strip() for x in (ext or "").split(",") if x.strip()])
            else:
                head = ("c", [ext.strip()] if ext else [], [x.strip() for x in (imp or "").split(",") if x.strip()])
            continue
        m2 = re.match(r'\s+descriptor: (\S+)', line)
        if not m2 and "(" in line and line.strip().endswith(";"): last = line.strip()
        if m2 and last:
            nm = re.search(r'(\S+)\(', last)
            if nm:
                meths.append((nm.group(1).split(".")[-1], m2.group(1), "abstract" in last.split("(")[0], last))
            last = None
    cache[name] = (head, meths)
    return cache[name]
def strip_generic(s): return re.sub(r'<.*?>', '', s)
total = 0
res = []
for f in sorted(os.listdir(OUT + "/dexvm/sys")):
    if not f.endswith(".class") or f.endswith("Defaults.class"): continue
    cn = "dexvm.sys." + f[:-6].replace("$", "$")
    head, meths = info(cn)
    if head is None or head[0] != "c": continue
    if not any("abstract" in l for l in []): pass
    # 実装済み: このクラスと、Stub より手前の親
    impl = set(); ifaces = []; c = cn; abstract_cls = False
    while c and c != "java.lang.Object":
        h, ms = info(strip_generic(c))
        if h is None: break
        if c.endswith("$Stub"):
            ifaces += [strip_generic(x) for x in h[2]]
            break
        if not c.endswith("Defaults"):
            for (n, d, ab, _) in ms:
                if not ab: impl.add(n + d)
        ifaces += [strip_generic(x) for x in h[2]]
        c = strip_generic(h[1][0]) if h[1] else None
    miss = []
    seen = set()
    stack = list(ifaces)
    while stack:
        i = stack.pop()
        if i in seen or not i.startswith("android.") and not i.startswith("com.android."): continue
        seen.add(i)
        h, ms = info(i)
        if h is None: continue
        if h[0] == "i": stack += [strip_generic(x) for x in h[1]]
        for (n, d, ab, line) in ms:
            if ab and (n + d) not in impl and n not in ("asBinder",):
                miss.append((n, d))
    miss = sorted(set(miss))
    if miss:
        total += len(miss)
        res.append((cn[10:], miss))
for cn, miss in res:
    print(cn, len(miss))
    if len(sys.argv) > 3:
        for n, d in miss: print("   ", n + d)
print("total", total)
