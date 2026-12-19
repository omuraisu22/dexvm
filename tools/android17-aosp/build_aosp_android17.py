#!/usr/bin/env python3
"""DexVM のブラウザ版デモに同梱する「AOSP 版 android17」を、オープンソースの物だけから作る。

  python3 build_aosp_android17.py --out ../../docs/demo/android17 [--work 作業フォルダ]

材料（すべてネットから取る。どれも配り直してよいライセンス）:
  ・Robolectric の android-all 17（Maven Central、Apache 2.0。AOSP のソースから作った Android 17 / API 37 の framework）
      → framework.jar などのクラス、framework-res の資源、ICU のデータ、タイムゾーン
  ・AOSP の libcore（android-17.0.0_r1、GPL v2 + Classpath 例外 ほか）→ ここでコンパイルして core-oj.jar・core-libart.jar
  ・AOSP の external/bouncycastle（android-17.0.0_r1）→ bouncycastle.jar
  ・AOSP の frameworks/base のソース（android-17.0.0_r1）の @ChangeId → system/etc/compatconfig/*.xml（compat_from_aosp.py）
  ・AOSP の Roboto（Apache 2.0）・Noto Sans CJK（SIL OFL 1.1）のフォント、Virtual.kcm（Apache 2.0）
  ・d8（r8.jar、Google の Maven、BSD 3-Clause）で dex に直す
要るもの: Python 3.8+、JDK 21（javac・java）、ネット、空き 3 GB ほど、メモリ 12 GB ほど。
jar の分け方は jarmap.tsv.gz（クラス名 → Android 17 の jar の名前）に合わせる。
"""
import argparse, base64, gzip, hashlib, io, json, os, re, shutil, subprocess, sys, tarfile, urllib.request, zipfile

TAG = "android-17.0.0_r2"
LIBCORE_TAG = "android-17.0.0_r1"   # 端末の Android 17（2026 年春の版）に近い方。r2 は StandardCharsets に UTF-32 が増えていて DexVM で落ちる
ROBO_VER = "17-robolectric-16653203"
ROBO_URL = "https://repo1.maven.org/maven2/org/robolectric/android-all/%s/android-all-%s.jar" % (ROBO_VER, ROBO_VER)
R8_URL = "https://dl.google.com/android/maven2/com/android/tools/r8/8.13.25/r8-8.13.25.jar"
GITILES = "https://android.googlesource.com/platform/"
HERE = os.path.dirname(os.path.abspath(__file__))
MIN_API = "36"


def log(*a):
    print(*a, flush=True)


def fetch(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        return dest
    log("  落とす:", url)
    tmp = dest + ".part"
    with urllib.request.urlopen(url, timeout=600) as r, open(tmp, "wb") as f:
        shutil.copyfileobj(r, f, 1 << 22)
    os.replace(tmp, dest)
    return dest


def gitiles_file(repo, path, dest, tag=None):
    if os.path.exists(dest):
        return dest
    url = GITILES + repo + "/+/refs/tags/" + (tag or TAG) + "/" + path + "?format=TEXT"
    log("  落とす:", repo, path)
    with urllib.request.urlopen(url, timeout=600) as r:
        data = base64.b64decode(r.read())
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    open(dest, "wb").write(data)
    return dest


def run(cmd, cwd=None, log_to=None):
    r = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = r.stdout.decode("utf-8", "replace")
    if log_to:
        open(log_to, "w").write(out)
    if r.returncode != 0:
        sys.exit("失敗: " + " ".join(cmd[:4]) + " …\n" + out[-3000:])
    return out


# ---------- libcore（core-oj・core-libart） ----------
def bp_groups(root):
    groups = {}
    for f in ["JavaLibrary.bp", "openjdk_java_files.bp", "non_openjdk_java_files.bp"]:
        s = open(os.path.join(root, f), encoding="utf-8").read()
        for m in re.finditer(r'filegroup\s*\{(.*?)\n\}', s, re.S):
            b = m.group(1)
            n = re.search(r'name:\s*"([^"]+)"', b)
            if not n:
                continue
            def lst(key):
                mm = re.search(key + r':\s*\[(.*?)\]', b, re.S)
                return re.findall(r'"([^"]+)"', mm.group(1)) if mm else []
            groups[n.group(1)] = (lst(r'\bsrcs'), lst(r'exclude_srcs'))
    import glob
    def expand(name):
        srcs, ex = groups[name]
        out = []
        for s in srcs:
            if s.startswith(":"):
                if s[1:] in groups:
                    out += expand(s[1:])
            elif "*" in s:
                out += [os.path.relpath(p, root) for p in glob.glob(os.path.join(root, s), recursive=True)]
            else:
                out.append(s)
        exs = set()
        for e in ex:
            exs |= set(os.path.relpath(p, root) for p in glob.glob(os.path.join(root, e), recursive=True)) if "*" in e else {e}
        return [o for o in out if o not in exs]
    return lambda g: sorted(set(expand(g)))


def build_libcore(work, robo, r8):
    lc = os.path.join(work, "libcore")
    if not os.path.isdir(os.path.join(lc, "ojluni")):
        tgz = fetch(GITILES + "libcore/+archive/refs/tags/" + LIBCORE_TAG + ".tar.gz", os.path.join(work, "libcore-" + LIBCORE_TAG + ".tgz"))
        os.makedirs(lc, exist_ok=True)
        with tarfile.open(tgz) as t:
            t.extractall(lc)
    exp = bp_groups(lc)
    oj = [os.path.join(lc, f) for f in exp("core_oj_java_files")]
    art = [os.path.join(lc, f) for f in exp("core_libart_java_files")]
    stub = os.path.join(work, "stub", "android", "annotation", "RemovedFromApi.java")
    os.makedirs(os.path.dirname(stub), exist_ok=True)
    open(stub, "w").write("package android.annotation;\nimport java.lang.annotation.*;\n"
                          "/** Stand-in for frameworks/base android.annotation.RemovedFromApi (source-only). */\n"
                          "@Retention(RetentionPolicy.SOURCE) @Target({ElementType.TYPE, ElementType.METHOD, ElementType.CONSTRUCTOR, ElementType.FIELD})\n"
                          "public @interface RemovedFromApi {}\n")
    out = os.path.join(work, "core-classes")
    shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
    lst = os.path.join(work, "core-srcs.txt")
    open(lst, "w").write("\n".join(oj + art + [os.path.join(lc, "luni/src/module/java/module-info.java"), stub]))
    log("  libcore を javac でコンパイル（%d 個）" % (len(oj) + len(art)))
    run(["javac", "-J-Xmx6g", "-nowarn", "-encoding", "UTF-8", "--system=none", "--patch-module", "java.base=" + robo,
         "-source", "21", "-target", "21", "-XDstringConcat=inline", "-proc:none", "-d", out, "@" + lst], log_to=os.path.join(work, "javac.log"))
    for p in ("android/annotation/RemovedFromApi.class", "module-info.class"):
        if os.path.exists(os.path.join(out, p)):
            os.remove(os.path.join(out, p))
    # core-libart に入るクラス（ファイルの package と名前から）
    art_keys = set()
    for f in art:
        m = re.search(r'^\s*package\s+([\w.]+)\s*;', open(f, encoding="utf-8", errors="replace").read(), re.M)
        art_keys.add(((m.group(1).replace(".", "/") if m else ""), os.path.basename(f)[:-5]))
    parts = {"core-oj": [], "core-libart": []}
    for dp, _, fs in os.walk(out):
        for f in fs:
            rel = os.path.relpath(os.path.join(dp, f), out)
            key = (os.path.dirname(rel), f[:-6].split("$")[0])
            parts["core-libart" if key in art_keys else "core-oj"].append(rel)
    dexes = {}
    for name, files in parts.items():
        d = os.path.join(work, "dex-" + name); shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
        l = os.path.join(work, name + ".txt"); open(l, "w").write("\n".join(files))
        log("  d8:", name, len(files), "クラス")
        run(["java", "-Xmx8g", "-cp", r8, "com.android.tools.r8.D8", "--release", "--min-api", MIN_API, "--android-platform-build",
             "--lib", robo, "--lib", out, "--output", d, "@" + l], cwd=out)
        dexes[name] = d
    # Java の資源（security.properties など）は core-oj.jar に
    res = {}
    for base in ("luni/src/main/java", "ojluni/src/main/resources"):
        b = os.path.join(lc, base)
        for dp, _, fs in os.walk(b):
            for f in fs:
                if f.endswith(".java"):
                    continue
                full = os.path.join(dp, f)
                rel = os.path.relpath(full, b)
                if base.startswith("luni") and rel not in ("java/util/logging/logging.properties", "java/security/security.properties"):
                    continue
                res[rel] = full
    return out, dexes, res


# ---------- bouncycastle（AOSP の external/bouncycastle、MIT。com.android.org.bouncycastle に移した版） ----------
def build_bouncycastle(work, robo, core_out, r8):
    bc = os.path.join(work, "bouncycastle")
    if not os.path.isdir(os.path.join(bc, "repackaged")):
        tgz = fetch(GITILES + "external/bouncycastle/+archive/refs/tags/" + LIBCORE_TAG + ".tar.gz", os.path.join(work, "bouncycastle.tgz"))
        os.makedirs(bc, exist_ok=True)
        with tarfile.open(tgz) as t:
            t.extractall(bc)
    srcs = []
    for dp, _, fs in os.walk(os.path.join(bc, "repackaged/bcprov/src/main/java")):
        srcs += [os.path.join(dp, f) for f in fs if f.endswith(".java")]
    out = os.path.join(work, "bc-classes"); shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
    l = os.path.join(work, "bc-srcs.txt"); open(l, "w").write("\n".join(srcs))
    log("  bouncycastle を javac でコンパイル（%d 個）" % len(srcs))
    run(["javac", "-J-Xmx4g", "-nowarn", "-encoding", "UTF-8", "--release", "21", "-proc:none", "-cp", robo, "-d", out, "@" + l],
        log_to=os.path.join(work, "javac-bc.log"))
    files = []
    for dp, _, fs in os.walk(out):
        files += [os.path.relpath(os.path.join(dp, f), out) for f in fs]
    d = os.path.join(work, "dex-bouncycastle"); shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
    l = os.path.join(work, "bc.txt"); open(l, "w").write("\n".join(files))
    run(["java", "-Xmx6g", "-cp", r8, "com.android.tools.r8.D8", "--release", "--min-api", MIN_API, "--android-platform-build",
         "--lib", core_out, "--lib", robo, "--output", d, "@" + l], cwd=out)
    return d


# ---------- Robolectric の framework → Android 17 と同じ jar の分け方 ----------
def build_framework(work, robo, core_out, r8):
    rc = os.path.join(work, "robo-classes")
    if not os.path.isdir(os.path.join(rc, "android")):
        log("  Robolectric の jar を開く")
        with zipfile.ZipFile(robo) as z:
            for n in z.namelist():
                if n.startswith(("native/", "META-INF/")):
                    continue
                z.extract(n, rc)
    jarmap = {}
    with gzip.open(os.path.join(HERE, "jarmap.tsv.gz"), "rt") as f:
        for line in f:
            c, j = line.rstrip("\n").split("\t")
            jarmap[c] = j
    ours = set()
    for dp, _, fs in os.walk(core_out):
        for f in fs:
            ours.add(os.path.relpath(os.path.join(dp, f), core_out))
    groups = {}
    allrel = []
    for dp, _, fs in os.walk(rc):
        for f in fs:
            if not f.endswith(".class"):
                continue
            rel = os.path.relpath(os.path.join(dp, f), rc)
            if rel in ours or "/" not in rel:
                continue
            allrel.append(rel)   # 入れ子のクラスがそろうように、d8 には全部を渡す
            j = jarmap.get("L" + rel[:-6] + ";")
            if j and j not in ("core-oj.jar", "core-libart.jar"):
                groups.setdefault(j, []).append(rel)
    log("  Robolectric のクラス %d 個を %d 個の jar に分ける" % (sum(map(len, groups.values())), len(groups)))
    pc = os.path.join(work, "dex-perclass")
    if not os.path.isdir(pc):
        l = os.path.join(work, "robo-all.txt")
        open(l, "w").write("\n".join(allrel))
        os.makedirs(pc)
        log("  d8: クラスごとの dex に（1〜2 分）")
        run(["java", "-Xmx12g", "-cp", r8, "com.android.tools.r8.D8", "--release", "--min-api", MIN_API, "--android-platform-build",
             "--intermediate", "--file-per-class-file", "--lib", core_out, "--output", pc, "@" + l], cwd=rc)
    dexes = {}
    for j, rels in sorted(groups.items()):
        d = os.path.join(work, "dex-fw", j[:-4]); shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
        l = os.path.join(work, "m.txt")
        open(l, "w").write("\n".join(os.path.join(pc, r[:-6] + ".dex") for r in rels))
        run(["java", "-Xmx8g", "-cp", r8, "com.android.tools.r8.D8", "--release", "--min-api", MIN_API, "--android-platform-build",
             "--lib", core_out, "--output", d, "@" + l])
        dexes[j] = d
    return rc, dexes


COMPAT_DIRS = ("core/java", "telephony/java", "media/java", "graphics/java", "keystore/java", "rs/java", "location/java", "apex", "services")


def build_compat(work, out):
    """frameworks/base のソースの @ChangeId から /system/etc/compatconfig/*.xml を作る（端末の物と同じ中身になる）。"""
    import compat_from_aosp as cfa
    src = os.path.join(work, "fwbase")
    files = {"framework": [], "location": [], "services": []}
    for d in COMPAT_DIRS:
        dd = os.path.join(src, d.replace("/", "_"))
        if not os.path.isdir(dd):
            tgz = fetch(GITILES + "frameworks/base/+archive/refs/tags/" + LIBCORE_TAG + "/" + d + ".tar.gz", dd + ".tgz")
            tmp = dd + ".part"; shutil.rmtree(tmp, ignore_errors=True); os.makedirs(tmp)
            with tarfile.open(tgz) as t:
                t.extractall(tmp, members=[m for m in t.getmembers() if m.isfile() and m.name.endswith(".java")])
            os.replace(tmp, dd)
        for dp, _, fs in os.walk(dd):
            rel = os.path.relpath(dp, dd).replace(os.sep, "/") + "/"
            if "/tests/" in "/" + rel or "/test/" in "/" + rel:
                continue
            for f in fs:
                full = os.path.join(dp, f)
                if "ChangeId" not in open(full, encoding="utf-8", errors="replace").read():
                    continue
                if d == "services" or (d == "apex" and "/service/" in "/" + rel):
                    files["services"].append(full)
                elif d == "location/java":
                    files["location"].append(full)
                else:
                    files["framework"].append(full)
    for name, fl in files.items():
        items = cfa.parse(sorted(fl))
        dest = os.path.join(out, "system/etc/compatconfig/" + {"location": "framework-location-compat-config.xml"}.get(name, name + "-platform-compat-config.xml"))
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        cfa.write(dest, items)
        log("  compatconfig %s: %d" % (name, len(items)))


def write_jar(path, dexdir, resources=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with zipfile.ZipFile(path, "w") as z:
        names = sorted(os.listdir(dexdir), key=lambda n: (len(n), n))
        for n in names:
            z.write(os.path.join(dexdir, n), n, compress_type=zipfile.ZIP_STORED)   # DexVM は無圧縮の dex を一部ずつ読む
        for rel, full in sorted((resources or {}).items()):
            z.write(full, rel, compress_type=zipfile.ZIP_DEFLATED)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--work", default="android17-aosp-work")
    a = ap.parse_args()
    work = os.path.abspath(a.work); out = os.path.abspath(a.out)
    os.makedirs(work, exist_ok=True)
    for t in ("javac", "java"):
        if not shutil.which(t):
            sys.exit(t + " がありません（JDK 21 を入れてください）")
    log("1. 材料を落とす")
    robo = fetch(ROBO_URL, os.path.join(work, "android-all.jar"))
    r8 = fetch(R8_URL, os.path.join(work, "r8.jar"))
    fdir = os.path.join(work, "src")
    roboto = gitiles_file("external/roboto-fonts", "font/3.015/Roboto-Regular.ttf", os.path.join(fdir, "Roboto-Regular.ttf"))
    cjk = gitiles_file("external/noto-fonts", "notosanscjk/NotoSansCJK-Regular.ttc", os.path.join(fdir, "NotoSansCJK-Regular.ttc"))
    kcm = gitiles_file("frameworks/base", "data/keyboards/Virtual.kcm", os.path.join(fdir, "Virtual.kcm"))
    notices = {
        "robolectric-android-all.txt": None,
        "libcore-NOTICE.txt": ("libcore", "NOTICE", LIBCORE_TAG), "libcore-LICENSE.txt": ("libcore", "LICENSE", LIBCORE_TAG),
        "roboto-fonts-NOTICE.txt": ("external/roboto-fonts", "NOTICE"), "noto-cjk-NOTICE.txt": ("external/noto-fonts", "notosanscjk/NOTICE"),
        "frameworks-base-NOTICE.txt": ("frameworks/base", "NOTICE"),
        "bouncycastle-NOTICE.txt": ("external/bouncycastle", "NOTICE", LIBCORE_TAG),
    }
    log("2. libcore から core-oj.jar・core-libart.jar")
    core_out, core_dex, core_res = build_libcore(work, robo, r8)
    log("2b. bouncycastle")
    bc_dex = build_bouncycastle(work, robo, core_out, r8)
    log("3. Robolectric の framework を dex に")
    rc, fw_dex = build_framework(work, robo, core_out, r8)
    log("4. android17 の並びに置く")
    shutil.rmtree(out, ignore_errors=True)
    dev = [l.strip() for l in open(os.path.join(HERE, "bootclasspath-device.txt")) if l.strip() and not l.startswith("#")]
    bcp = ["dexvm-sys.jar"]
    for p in dev:
        name = os.path.basename(p)
        if name == "core-oj.jar":
            write_jar(os.path.join(out, p.lstrip("/")), core_dex["core-oj"], core_res)
        elif name == "core-libart.jar":
            write_jar(os.path.join(out, p.lstrip("/")), core_dex["core-libart"])
        elif name == "bouncycastle.jar":
            write_jar(os.path.join(out, p.lstrip("/")), bc_dex)
        elif name in fw_dex:
            write_jar(os.path.join(out, p.lstrip("/")), fw_dex[name])
        else:
            log("  入れない（クラスが無い）:", p)
            continue
        bcp.append(p)
    open(os.path.join(out, "bootclasspath.txt"), "w").write("\n".join(bcp) + "\n")
    # framework-res.apk（Robolectric の資源の表・資源・assets）
    fr = os.path.join(out, "system/framework/framework-res.apk")
    with zipfile.ZipFile(fr, "w") as z:
        z.write(os.path.join(rc, "AndroidManifest.xml"), "AndroidManifest.xml", compress_type=zipfile.ZIP_DEFLATED)
        z.write(os.path.join(rc, "resources.arsc"), "resources.arsc", compress_type=zipfile.ZIP_STORED)
        for base in ("res", "assets"):
            for dp, _, fs in os.walk(os.path.join(rc, base)):
                for f in sorted(fs):
                    full = os.path.join(dp, f)
                    z.write(full, os.path.relpath(full, rc), compress_type=zipfile.ZIP_STORED)
    def put(src, rel):
        d = os.path.join(out, rel); os.makedirs(os.path.dirname(d), exist_ok=True); shutil.copyfile(src, d)
    put(os.path.join(rc, "icu/icudt78l.dat"), "apex/com.android.i18n/etc/icu/icudt78l.dat")
    zi = os.path.join(rc, "usr/share/zoneinfo")
    head = open(os.path.join(zi, "tzdata"), "rb").read(12).decode("ascii", "replace")   # "tzdata2025c"
    ver = "010.001|" + head[6:11] + "|001"
    for base in ("apex/com.android.tzdata/etc/tz", "apex/com.android.tzdata/etc/tz/versioned/10"):
        put(os.path.join(zi, "tzdata"), base + "/tzdata")
        open(os.path.join(out, base, "tz_version"), "w").write(ver)
    for f in ("tzlookup.xml", "telephonylookup.xml"):
        put(os.path.join(zi, f), "apex/com.android.tzdata/etc/tz/versioned/10/" + f)
    put(roboto, "system/fonts/Roboto-Regular.ttf")
    put(cjk, "system/fonts/NotoSansCJK-Regular.ttc")
    put(kcm, "system/usr/keychars/Virtual.kcm")
    for f in ("fonts.xml", "font_fallback.xml"):
        put(os.path.join(HERE, f), "system/etc/" + f)
    os.makedirs(os.path.join(out, "system/etc/security/cacerts"), exist_ok=True)
    log("5. compat の設定")
    sys.path.insert(0, HERE)
    build_compat(work, out)
    # ライセンスの表示
    nd = os.path.join(out, "NOTICES"); os.makedirs(nd, exist_ok=True)
    for n, src in notices.items():
        if src is None:
            continue
        gitiles_file(src[0], src[1], os.path.join(nd, n), *src[2:])
    shutil.copyfile(os.path.join(HERE, "README.md"), os.path.join(nd, "README.md"))
    # デモの Service Worker が使う一覧（場所\t大きさ）
    idx = []
    for dp, _, fs in os.walk(out):
        for f in fs:
            rel = os.path.relpath(os.path.join(dp, f), out).replace(os.sep, "/")
            if rel != "index.txt" and not rel.startswith("NOTICES/"):
                idx.append("%s\t%d" % (rel, os.path.getsize(os.path.join(dp, f))))
    open(os.path.join(out, "index.txt"), "w").write("\n".join(sorted(idx)) + "\n")
    total = sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(out) for f in fs)
    big = max(((os.path.getsize(os.path.join(dp, f)), os.path.join(dp, f)) for dp, _, fs in os.walk(out) for f in fs))
    log("できました: %s（%d MB、いちばん大きいファイル %d MB: %s）" % (out, total >> 20, big[0] >> 20, os.path.relpath(big[1], out)))


if __name__ == "__main__":
    main()
