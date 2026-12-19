#!/usr/bin/env python3
"""DexVM の本物モードで使う Android 17 の端末ファイル（android17/ フォルダ）を、
Google の Android SDK のエミュレータ用システムイメージから取り出す道具。

  python3 fetch_android17.py [--zip 落としたzip] [--work 作業フォルダ] [--out 出力先]

  ・--pack を付けると、できた物を android17.zip にもまとめます（ブラウザ版デモで、スマホから選ぶ時に）。
  ・--zip を付けないと、dl.google.com の SDK の一覧（sys-img2-*.xml）から場所を調べて落とします（約 2.1 GB）。
  ・取り出した物は files.txt（1418 個・それぞれの sha256）と比べて、同じ中身かを確かめます。
  ・要るもの: Python 3.8 以上、e2fsprogs の debugfs と erofs-utils の fsck.erofs
    （Linux は e2fsprogs・erofs-utils パッケージ、macOS は brew install e2fsprogs erofs-utils）。
    root も、ループマウントも要りません。作業には空きが 15 GB ほど要ります。

The image is distributed by Google under the Android SDK License Agreement; this tool only downloads it from
Google and extracts files on your own machine. Nothing from the image is included in this repository.
"""
import argparse, hashlib, os, re, shutil, struct, subprocess, sys, urllib.request, zipfile

PKG = "system-images;android-37.0;google_apis;x86_64"
REPO = "https://dl.google.com/android/repository/sys-img/google_apis/"
LISTS = ["sys-img2-4.xml", "sys-img2-3.xml", "sys-img2-2.xml", "sys-img2-1.xml"]
EXPECT = {"url": "x86_64-37.0_r08.zip", "size": 2143899425, "sha1": "a266cfbcf4d6c769b166c0af4d68eff0e4f4a5e3"}
HERE = os.path.dirname(os.path.abspath(__file__))
SYSTEM_DIRS = ["etc", "fonts", "framework", "usr"]   # /system の中で使う物
APEX_DIRS = ["etc", "javalib"]                        # APEX の中で使う物


def log(*a):
    print(*a, flush=True)


# ---------- 1. イメージの場所と落とし方 ----------
def find_package():
    for name in LISTS:
        try:
            with urllib.request.urlopen(REPO + name, timeout=60) as r:
                xml = r.read().decode("utf-8", "replace")
        except Exception as e:
            log("  一覧", name, "は読めません:", e)
            continue
        m = re.search(r'<remotePackage path="' + re.escape(PKG) + r'".*?</remotePackage>', xml, re.S)
        if not m:
            continue
        b = m.group(0)
        url = re.search(r"<url>([^<]+)</url>", b).group(1)
        size = int(re.search(r"<size>(\d+)</size>", b).group(1))
        sha1 = re.search(r'<checksum[^>]*type="sha1"[^>]*>([0-9a-f]+)</checksum>', b).group(1)
        log("  一覧", name, "で見つけました:", url, size, "バイト")
        return {"url": url, "size": size, "sha1": sha1}
    log("  一覧から見つからなかったので、作った時の値を使います")
    return dict(EXPECT)


def sha1_of(path):
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            h.update(b)
    return h.hexdigest()


def download(pkg, dest):
    if pkg["url"] != EXPECT["url"] or pkg["sha1"] != EXPECT["sha1"]:
        log("  注意: 一覧の版（" + pkg["url"] + "）が、DexVM で確かめた版（" + EXPECT["url"] + "）と違います。取り出した物の確かめで違いが出るかもしれません")
    if os.path.exists(dest) and os.path.getsize(dest) == pkg["size"] and sha1_of(dest) == pkg["sha1"]:
        log("  もう落としてあります:", dest)
        return
    url = REPO + pkg["url"]
    have = os.path.getsize(dest) if os.path.exists(dest) else 0
    if have > pkg["size"]:
        os.remove(dest); have = 0
    log("  落とします:", url, "（" + str(pkg["size"] // (1 << 20)) + " MB）")
    req = urllib.request.Request(url, headers={"Range": "bytes=%d-" % have} if have else {})
    with urllib.request.urlopen(req, timeout=120) as r, open(dest, "ab" if have and r.status == 206 else "wb") as f:
        done = have if r.status == 206 else 0
        while True:
            b = r.read(1 << 22)
            if not b:
                break
            f.write(b); done += len(b)
            print("\r  %d / %d MB" % (done >> 20, pkg["size"] >> 20), end="", flush=True)
    print()
    if os.path.getsize(dest) != pkg["size"] or sha1_of(dest) != pkg["sha1"]:
        sys.exit("落とした zip の大きさか sha1 が一覧と合いません。消してもう一度動かしてください: " + dest)


# ---------- 2. zip → system.img（GPT の円盤）→ super → system パーティション ----------
def extract_member(zpath, member_suffix, dest):
    with zipfile.ZipFile(zpath) as z:
        names = [n for n in z.namelist() if n.endswith(member_suffix)]
        if not names:
            sys.exit("zip の中に " + member_suffix + " がありません")
        info = z.getinfo(names[0])
        if os.path.exists(dest) and os.path.getsize(dest) == info.file_size:
            return
        log("  取り出します:", names[0], "（" + str(info.file_size >> 20) + " MB）")
        with z.open(info) as s, open(dest, "wb") as d:
            shutil.copyfileobj(s, d, 1 << 22)


def gpt_partitions(img):
    with open(img, "rb") as f:
        f.seek(512); h = f.read(92)
        if h[:8] != b"EFI PART":
            return None
        lba, n, sz = struct.unpack("<QII", h[72:88])
        f.seek(lba * 512)
        out = {}
        for _ in range(n):
            e = f.read(sz)
            if e[:16] == b"\0" * 16:
                continue
            first, last = struct.unpack("<QQ", e[32:48])
            name = e[56:128].decode("utf-16le").rstrip("\0")
            out[name] = (first * 512, (last - first + 1) * 512)
        return out


def lp_extract(img, base, want, dest):
    """動的パーティション（super）の lp メタデータを読み、want の名前の論理パーティションを dest に書く（1 つの円盤・まっすぐな範囲だけ）"""
    with open(img, "rb") as f:
        m = base + 4096 * 3
        f.seek(m); h = f.read(256)
        magic, _maj, _min, hs = struct.unpack("<IHHI", h[:12])
        if magic != 0x414C5030:
            sys.exit("super の lp メタデータが見つかりません")
        po, pn, ps, eo, en, es = struct.unpack("<12I", h[80:128])[:6]
        f.seek(m + hs + po); parts = [f.read(ps) for _ in range(pn)]
        f.seek(m + hs + eo); exts = [struct.unpack("<QIQI", f.read(es)[:24]) for _ in range(en)]
        for p in parts:
            name = p[:36].rstrip(b"\0").decode()
            if name not in (want, want + "_a"):
                continue
            fe, ne = struct.unpack("<II", p[40:48])
            log("  super から", name, "を書きます")
            with open(dest, "wb") as o:
                for (ns, tt, td, _ts) in exts[fe:fe + ne]:
                    if tt == 0:
                        f.seek(base + td * 512); left = ns * 512
                        while left:
                            b = f.read(min(left, 1 << 24)); o.write(b); left -= len(b)
                    else:
                        o.write(b"\0" * (ns * 512))
            return
    sys.exit("super の中に " + want + " がありません")


# ---------- 3. ext4 から取り出す（debugfs） ----------
def debugfs(img, cmd):
    r = subprocess.run(["debugfs", "-R", cmd, img], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return r.stdout.decode("utf-8", "replace"), r.stderr.decode("utf-8", "replace")


def ls_names(img, path):
    out, _ = debugfs(img, "ls -p " + path)
    names = []
    for line in out.splitlines():
        # 形: /inode/mode/uid/gid/名前/大きさ/
        parts = line.strip().strip("/").split("/")
        if len(parts) >= 5 and parts[4] not in (".", ".."):
            names.append(parts[4])
    return names


def rdump(img, src, dst):
    os.makedirs(dst, exist_ok=True)
    _, err = debugfs(img, "rdump %s %s" % (src, dst))
    if "not found" in err.lower():
        return False
    return True


def ext4_root(img):
    """system-as-root なら /system の下、そうでなければ / の下"""
    return "/system" if "system" in ls_names(img, "/") and "framework" in ls_names(img, "/system") else ""


def apex_name(manifest):
    """apex_manifest.pb（protobuf）の 1 番目の欄（name）"""
    i = 0
    while i < len(manifest):
        key = manifest[i]; i += 1
        field, wt = key >> 3, key & 7
        if wt == 2:
            n = 0; shift = 0
            while True:
                b = manifest[i]; i += 1; n |= (b & 0x7F) << shift; shift += 7
                if not b & 0x80:
                    break
            if field == 1:
                return manifest[i:i + n].decode()
            i += n
        elif wt == 0:
            while manifest[i] & 0x80:
                i += 1
            i += 1
        elif wt == 5:
            i += 4
        elif wt == 1:
            i += 8
        else:
            break
    return None


def is_erofs(img):
    with open(img, "rb") as f:
        f.seek(1024)
        return f.read(4) == b"\xe2\xe1\xf5\xe0"


def payload_of(apex_path, dest):
    with zipfile.ZipFile(apex_path) as z:
        names = z.namelist()
        if "apex_payload.img" in names:
            with z.open("apex_payload.img") as s, open(dest, "wb") as d:
                shutil.copyfileobj(s, d, 1 << 22)
            return True
        if "original_apex" in names:   # .capex（圧縮した APEX）の中の .apex
            inner = dest + ".apex"
            with z.open("original_apex") as s, open(inner, "wb") as d:
                shutil.copyfileobj(s, d, 1 << 22)
            ok = payload_of(inner, dest); os.remove(inner); return ok
    return False


# ---------- 4. 全体 ----------
def main():
    ap = argparse.ArgumentParser(description="Android 17 の端末ファイル（DexVM の android17/）を SDK のシステムイメージから取り出す")
    ap.add_argument("--zip", help="落としてある x86_64-37.0_r08.zip（無ければ dl.google.com から落とす）")
    ap.add_argument("--work", default="android17-work", help="作業フォルダ（終わったら消してよい。既定 android17-work）")
    ap.add_argument("--out", default="android17", help="出力先（既定 android17）")
    ap.add_argument("--pack", action="store_true", help="できた物を android17.zip にもまとめる（ブラウザ版デモでスマホから選ぶ時など）")
    a = ap.parse_args()
    if not shutil.which("debugfs"):
        sys.exit("debugfs が見つかりません（e2fsprogs を入れてください。macOS: brew install e2fsprogs のあと PATH に sbin を足す）")
    os.makedirs(a.work, exist_ok=True)
    zpath = a.zip
    if not zpath:
        log("1. イメージを落とす")
        pkg = find_package()
        zpath = os.path.join(a.work, pkg["url"])
        download(pkg, zpath)
    log("2. system.img を開く")
    disk = os.path.join(a.work, "system-disk.img")
    extract_member(zpath, "/system.img", disk)
    sysimg = os.path.join(a.work, "system.ext4")
    gpt = gpt_partitions(disk)
    if gpt and "super" in gpt:
        if not os.path.exists(sysimg):
            lp_extract(disk, gpt["super"][0], "system", sysimg)
    else:
        sysimg = disk   # 円盤ではなく、そのまま ext4 の場合
    root = ext4_root(sysimg)
    raw = os.path.join(a.work, "raw"); shutil.rmtree(raw, ignore_errors=True)
    log("3. /system の etc・fonts・framework・usr")
    for d in SYSTEM_DIRS:
        rdump(sysimg, root + "/" + d, os.path.join(raw, "system"))
    log("4. APEX の etc・javalib")
    apexdir = root + "/apex"
    tmp = os.path.join(a.work, "apex"); os.makedirs(tmp, exist_ok=True)
    skipped = []
    for n in sorted(ls_names(sysimg, apexdir)):
        if not (n.endswith(".apex") or n.endswith(".capex")):
            continue
        ap_file = os.path.join(tmp, n)
        debugfs(sysimg, "dump %s/%s %s" % (apexdir, n, ap_file))
        pl = os.path.join(tmp, n + ".payload")
        try:
            if not payload_of(ap_file, pl):
                continue
        except zipfile.BadZipFile:
            continue
        mf = os.path.join(tmp, n + ".manifest")
        ex = None
        if is_erofs(pl):   # EROFS の中身（圧縮していることがある）は erofs-utils の fsck.erofs で
            if not shutil.which("fsck.erofs"):
                log("  " + n + " は EROFS です。erofs-utils（fsck.erofs）が無いので飛ばします"); skipped.append(n)
                os.remove(ap_file); os.remove(pl); continue
            ex = os.path.join(tmp, n + ".x"); shutil.rmtree(ex, ignore_errors=True)
            subprocess.run(["fsck.erofs", "--extract=" + ex, pl], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if os.path.exists(os.path.join(ex, "apex_manifest.pb")):
                shutil.copyfile(os.path.join(ex, "apex_manifest.pb"), mf)
        else:
            debugfs(pl, "dump /apex_manifest.pb %s" % mf)
        name = apex_name(open(mf, "rb").read()) if os.path.exists(mf) else None
        if not name:
            log("  名前が分からない APEX を飛ばします:", n); skipped.append(n); continue
        for d in APEX_DIRS:
            if ex is not None:
                if os.path.isdir(os.path.join(ex, d)):
                    shutil.copytree(os.path.join(ex, d), os.path.join(raw, "apex", name, d), dirs_exist_ok=True)
            elif d in ls_names(pl, "/"):
                rdump(pl, "/" + d, os.path.join(raw, "apex", name))
        if ex is not None:
            shutil.rmtree(ex, ignore_errors=True)
        for p in (ap_file, pl, mf):
            if os.path.exists(p):
                os.remove(p)
    log("5. 要る物だけ並べて、中身を確かめる")
    want = []
    for line in open(os.path.join(HERE, "files.txt"), encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        p, size, sha = line.rstrip("\n").split("\t")
        want.append((p, int(size), sha))
    bad, missing = [], []
    for p, size, sha in want:
        src = os.path.join(raw, p)
        if not os.path.isfile(src):
            missing.append(p); continue
        dst = os.path.join(a.out, p)
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)
        h = hashlib.sha256(open(dst, "rb").read()).hexdigest()
        if h != sha:
            bad.append(p)
    os.makedirs(a.out, exist_ok=True)
    shutil.copyfile(os.path.join(HERE, "bootclasspath.txt"), os.path.join(a.out, "bootclasspath.txt"))
    log("  そろった %d 個 / %d 個（中身が違う %d 個・見つからない %d 個）" % (len(want) - len(missing), len(want), len(bad), len(missing)))
    if skipped:
        log("  飛ばした APEX:", " ".join(skipped))
    for p in missing[:20]:
        log("  見つからない:", p)
    for p in bad[:20]:
        log("  中身が違う:", p)
    if missing or bad:
        sys.exit(1)
    if a.pack:
        zp = os.path.abspath(a.out).rstrip("/") + ".zip"
        with zipfile.ZipFile(zp, "w", zipfile.ZIP_DEFLATED) as z:
            for d, _, fs in os.walk(a.out):
                for f in sorted(fs):
                    full = os.path.join(d, f)
                    z.write(full, "android17/" + os.path.relpath(full, a.out).replace(os.sep, "/"))
        log("zip にもまとめました: " + zp)
    log("できました: " + os.path.abspath(a.out) + "（iPad では DexVM のフォルダに android17 として置く。作業フォルダ " + a.work + " は消してかまいません）")


if __name__ == "__main__":
    main()
