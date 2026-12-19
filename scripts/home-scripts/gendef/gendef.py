# dexvm.sys の係で、まだ書いていない（abstract の）メソッドに「安全な既定の答え」を作る
# 使い方: gendef.py CP CLASSES SRCDIR  → SRCDIR/dexvm/sys/defaults/<名前>Defaults.java を書き、係の extends を変える
import subprocess, sys, re, os
CP, OUT, SRC = sys.argv[1], sys.argv[2], sys.argv[3]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
def javap(n):
    return subprocess.run(["javap", "-cp", CP, "-s", "-p", n], capture_output=True, text=True).stdout
cache = {}
def info(name):
    if name in cache: return cache[name]
    t = javap(name); head = None; meths = []; last = None
    for line in t.split("\n"):
        m = re.match(r'^(?:public |abstract |final |private |protected |static )*(class|interface) (\S+)(?: extends ([^{]+?))?(?: implements ([^{]+))? ?\{', line)
        if m and head is None:
            ext = m.group(3); imp = m.group(4)
            if m.group(1) == "interface": head = ("i", [x.strip() for x in split_top(ext or "")])
            else: head = ("c", [ext.strip()] if ext else [], [x.strip() for x in split_top(imp or "")])
            continue
        m2 = re.match(r'\s+descriptor: (\S+)', line)
        if not m2 and "(" in line and line.strip().endswith(";"): last = line.strip()
        if m2 and last:
            nm = re.search(r'(\S+)\(', last)
            if nm: meths.append((nm.group(1).split(".")[-1], m2.group(1), "abstract" in last.split("(")[0], last))
            last = None
    cache[name] = (head, meths); return cache[name]
def split_top(s):
    out = []; d = 0; cur = ""
    for ch in s:
        if ch == "<": d += 1
        if ch == ">": d -= 1
        if ch == "," and d == 0: out.append(cur); cur = ""
        else: cur += ch
    if cur.strip(): out.append(cur)
    return [x.strip() for x in out if x.strip()]
def sg(s): return re.sub(r'<.*>', '', s).strip()
def missing(cn):
    impl = set(); ifaces = []; c = cn; stub = None
    while c and c != "java.lang.Object":
        h, ms = info(sg(c))
        if h is None: return None, []
        if c.endswith("$Stub"): ifaces += [sg(x) for x in h[2]]; stub = c; break
        if not c.endswith("Defaults"):
            for (n, d, ab, _) in ms:
                if not ab: impl.add(n + d)
        ifaces += [sg(x) for x in h[2]]
        c = sg(h[1][0]) if h[1] else None
    miss = {}; seen = set(); stack = list(ifaces)
    while stack:
        i = stack.pop()
        if i in seen or not (i.startswith("android.") or i.startswith("com.android.")): continue
        seen.add(i)
        h, ms = info(i)
        if h is None: continue
        if h[0] == "i": stack += [sg(x) for x in h[1]]
        for (n, d, ab, line) in ms:
            if ab and (n + d) not in impl and n != "asBinder": miss[n + d] = line
    return stub, sorted(miss.items())
def jt(t): return t.replace("$", ".")
def default(ret):
    r = sg(ret)
    if r == "void": return None
    if r == "boolean": return "false"
    if r in ("int", "long", "short", "byte", "char", "float", "double"): return "(" + r + ") 0"
    if r.endswith("[]"): return "new " + re.sub(r'\[\]', '[0]', jt(r), count=1)
    if r in ("java.util.List", "java.util.ArrayList", "java.util.Collection"): return "new java.util.ArrayList<>()"
    if r in ("java.util.Map", "java.util.HashMap"): return "new java.util.HashMap<>()"
    if r in ("java.util.Set",): return "new java.util.HashSet<>()"
    if r.endswith(".ParceledListSlice"): return jt(r) + ".emptyList()"
    return "null"
DENY = {}
if os.environ.get("DENY"):
    for l in open(os.environ["DENY"]):
        a = l.rstrip("\n").split("\t")
        if len(a) == 3: DENY[(a[0], a[1])] = a[2]
DEC = {}
if os.environ.get("DEC"):
    for l in open(os.environ["DEC"]):
        a = l.rstrip("\n").split("\t")
        if len(a) >= 3: DEC[(a[0], a[1])] = (a[2], a[3] if len(a) > 3 else "", a[4] if len(a) > 4 else "")
import json
def js(x): return json.dumps(x, ensure_ascii=False)
def gen(line, svc=None, key=None):
    s = line.rstrip(";")
    s = re.sub(r'\s+throws\s+[^()]*$', '', s)
    pre, rest = s.split("(", 1)
    params = rest.rsplit(")", 1)[0]
    pre = re.sub(r'^(public |abstract |default |synchronized )+', '', pre.strip())
    if pre.startswith("<"): return None
    toks = pre.rsplit(" ", 1)
    ret, name = toks[0], toks[1].split(".")[-1]
    ps = split_top(params)
    decl = ", ".join(jt(p) + " p" + str(k) for k, p in enumerate(ps))
    d = default(ret)
    body = "" if d is None else " return " + d + "; "
    dec = DEC.get((svc, key))
    head = "    @Override public " + jt(ret) + " " + name + "(" + decl + ") { "
    nm = js("%SVC%." + name)
    if dec:
        kind, arg, note = dec
        cm = ("/* " + note.replace("*/", "") + " */ ") if note else ""
        if kind == "deny":
            if arg.startswith("!"): return head + "throw DefHit.denyMsg(" + nm + ", " + js(arg[1:]) + "); }"
            return head + "throw DefHit.deny(" + nm + ", " + js(arg) + "); }"
        if kind == "ok": return head + "/* 本物と同じ答え */ " + cm + body.strip() + (" }" if body.strip() else "}")
        if kind == "ret": return head + cm + "return " + arg + "; }"
        if kind == "need": return head + "DefHit.need(" + nm + ", " + js(arg) + ");" + body + "}"
        if kind == "throw":
            cls, msg = arg.split("|", 1)
            return head + "throw new " + cls + "(" + js(msg) + "); }"
        if kind == "nofeat": return head + "DefHit.nofeat(" + nm + ", " + js(note or arg) + ");" + body + "}"
        if kind == "impl": return head + "/* 手書き予定 */ DefHit.hit(" + nm + ");" + body + "}"
        raise SystemExit("bad kind " + kind)
    perm = DENY.get((svc, key))
    if perm:
        # 本物の Android でも、普通のアプリには持てない許可が要るメソッド: 本物と同じく SecurityException
        return "    @Override public " + jt(ret) + " " + name + "(" + decl + ") { throw DefHit.deny(\"%SVC%." + name + "\", \"" + perm + "\"); }"
    return "    @Override public " + jt(ret) + " " + name + "(" + decl + ") { DefHit.hit(\"%SVC%." + name + "\");" + body + "}"
total = 0
os.makedirs(SRC + "/dexvm/sys/defaults", exist_ok=True)
for f in sorted(os.listdir(OUT + "/dexvm/sys")):
    if not f.endswith(".class") or f.endswith("Defaults.class"): continue
    cn = "dexvm.sys." + f[:-6]
    h, _ = info(cn)
    if h is None or h[0] != "c": continue
    stub, miss = missing(cn)
    if not stub or not miss: continue
    simple = f[:-6].replace("$", "")
    lines = [g.replace("%SVC%", simple) for g in (gen(l, simple, k) for (k, l) in miss) if g]
    ctors = []
    for cl in javap(stub).split("\n"):
        m = re.match(r'\s*public \S+\$Stub\((.*)\);', cl)
        if m:
            ps = split_top(m.group(1))
            ctors.append("    protected " + simple + "Defaults(" + ", ".join(jt(p) + " c" + str(k) for k, p in enumerate(ps)) + ") { super(" + ", ".join("c" + str(k) for k in range(len(ps))) + "); }")
    lines = ctors + lines
    body = "package dexvm.sys;\n\n// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。\n// 本当の答えは係（" + f[:-6] + "）の方に書く。そちらに書くと、こちらは使われない。\n@SuppressWarnings({\"unchecked\", \"rawtypes\"})\npublic abstract class " + simple + "Defaults extends " + jt(stub) + " {\n" + "\n".join(lines) + "\n}\n"
    open(SRC + "/dexvm/sys/defaults/" + simple + "Defaults.java", "w").write(body)
    total += len(lines) - len(ctors)
    print(f[:-6], len(miss), len(lines))
print("total", total)
