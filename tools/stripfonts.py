#!/usr/bin/env python3
"""stripfonts.py — フォントから「字の形」を外して、幅・高さの表だけ残す（iPad に入れるファイルを小さくする）

DexVM（RealFonts.swift の FWSfnt）が読むのは head・hhea・OS/2・cmap・hmtx だけ。字を描くのはページ（iPad の字）。
使い方: stripfonts.py 入力フォルダ 出力フォルダ [そのまま残すファイル名 ...]
.ttf・.otf・.ttc を読む。ほかのファイルはそのまま写す。
"""
import os, shutil, struct, sys

KEEP = {b"cmap", b"head", b"hhea", b"hmtx", b"maxp", b"OS/2", b"name", b"post",
        b"fvar", b"avar", b"HVAR", b"STAT", b"vhea", b"vmtx"}


def pad4(b):
    return b + b"\0" * (-len(b) % 4)


def read_dir(data, off):
    """sfnt の表の一覧: (sfntVersion, [(tag, offset, length)])"""
    ver, n = struct.unpack_from(">IH", data, off)
    tabs = []
    for i in range(n):
        tag, _cs, o, l = struct.unpack_from(">4sIII", data, off + 12 + i * 16)
        tabs.append((tag, o, l))
    return ver, tabs


def checksum(b):
    b = pad4(b)
    return sum(struct.unpack(">%dI" % (len(b) // 4), b)) & 0xffffffff


def strip(data):
    """1 つのファイル（sfnt か ttc）を作り直す。表は元の場所が同じなら 1 つにまとめる（ttc の共有）"""
    if data[:4] == b"ttcf":
        _tag, ver, nf = struct.unpack_from(">4sII", data, 0)
        offs = list(struct.unpack_from(">%dI" % nf, data, 12))
        fonts = [read_dir(data, o) for o in offs]
        head_len = 12 + 4 * nf
    else:
        fonts = [read_dir(data, 0)]
        head_len = 0
    dirs_len = sum(12 + 16 * len([t for t in tabs if t[0] in KEEP]) for _v, tabs in fonts)
    pos = head_len + dirs_len
    pos += -pos % 4
    blobs, placed = [], {}
    for _v, tabs in fonts:
        for tag, o, l in tabs:
            if tag in KEEP and (o, l) not in placed:
                placed[(o, l)] = pos
                b = pad4(data[o:o + l])
                blobs.append(b)
                pos += len(b)
    out = bytearray()
    if head_len:
        out += struct.pack(">4sII", b"ttcf", 0x00010000, len(fonts))
        out += b"\0" * (4 * len(fonts))
    dir_offs = []
    for ver, tabs in fonts:
        keep = sorted([t for t in tabs if t[0] in KEEP], key=lambda t: t[0])
        dir_offs.append(len(out))
        n = len(keep)
        es = max(1 << (n.bit_length() - 1), 1) if n else 1
        out += struct.pack(">IHHHH", ver, n, es * 16, (es.bit_length() - 1), n * 16 - es * 16)
        for tag, o, l in keep:
            out += struct.pack(">4sIII", tag, checksum(data[o:o + l]), placed[(o, l)], l)
    out += b"\0" * (-len(out) % 4)
    for b in blobs:
        out += b
    if head_len:
        struct.pack_into(">%dI" % len(fonts), out, 12, *dir_offs)
    return bytes(out)


def main():
    src, dst = sys.argv[1], sys.argv[2]
    full = set(sys.argv[3:])
    os.makedirs(dst, exist_ok=True)
    before = after = 0
    for name in sorted(os.listdir(src)):
        p = os.path.join(src, name)
        if not os.path.isfile(p):
            continue
        data = open(p, "rb").read()
        before += len(data)
        if name in full or not name.lower().endswith((".ttf", ".otf", ".ttc")):
            out = data
        else:
            out = strip(data)
        open(os.path.join(dst, name), "wb").write(out)
        after += len(out)
    print("%.1f MB → %.1f MB" % (before / 1e6, after / 1e6))


if __name__ == "__main__":
    main()
