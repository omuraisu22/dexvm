# Maven の依存をたどって aar / jar を集める（Gradle の代わりの小さな道具）
import sys, os, re, urllib.request, xml.etree.ElementTree as ET
REPOS = ["https://dl.google.com/android/maven2/", "https://repo1.maven.org/maven2/"]
OUT = "deps"; os.makedirs(OUT, exist_ok=True)
def ver_key(v): return [int(x) if x.isdigit() else x for x in re.split(r'[.\-]', v)]
def fetch(path):
    for r in REPOS:
        try:
            with urllib.request.urlopen(r + path, timeout=30) as f: return f.read()
        except Exception: pass
    return None
def pom(g, a, v):
    d = fetch(f"{g.replace('.','/')}/{a}/{v}/{a}-{v}.pom")
    if d is None: print("no pom", g, a, v); return None
    d = re.sub(rb'xmlns="[^"]+"', b'', d, count=1)
    return ET.fromstring(d)
want = {}  # (g,a) -> v
def add(g, a, v):
    k = (g, a)
    if k in want and ver_key(want[k]) >= ver_key(v): return False
    want[k] = v; return True
queue = [tuple(x.split(':')) for x in sys.argv[1:]]
for g, a, v in queue: want[(g, a)] = v
seen = set()
while queue:
    g, a, v = queue.pop()
    if want.get((g, a)) != v or (g, a, v) in seen: continue
    seen.add((g, a, v))
    p = pom(g, a, v)
    if p is None: continue
    props = {e.tag: (e.text or '') for e in (p.find('properties') or [])}
    for d in p.findall('dependencies/dependency'):
        dg, da = d.findtext('groupId'), d.findtext('artifactId')
        dv = (d.findtext('version') or '').strip('[]')
        dv = re.sub(r'\$\{([^}]+)\}', lambda m: props.get(m.group(1), ''), dv)
        sc = d.findtext('scope') or 'compile'
        if sc not in ('compile', 'runtime') or d.findtext('optional') == 'true' or not dv: continue
        if ',' in dv: dv = dv.split(',')[0]
        if add(dg, da, dv): queue.append((dg, da, dv))
for (g, a), v in sorted(want.items()):
    base = f"{g.replace('.','/')}/{a}/{v}/{a}-{v}"
    for ext in ("aar", "jar"):
        fn = f"{OUT}/{a}-{v}.{ext}"
        if os.path.exists(fn): break
        d = fetch(base + "." + ext)
        if d: open(fn, "wb").write(d); break
    else: print("missing", g, a, v)
    print(g, a, v)
