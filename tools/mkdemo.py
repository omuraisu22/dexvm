#!/usr/bin/env python3
"""ブラウザ版デモのページ（docs/demo/run.html）を app/DexVMPage.swift から作る。
   先に tools/mkpage.py で web/ から app/DexVMPage.swift を作っておくこと。
   wasm（dexvm.wasm・dexvm-mt.wasm）と dexvm-sys.jar は、ビルドしたものを docs/demo/ と docs/demo/files/ に手で置く。"""
import os, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(root, "app", "DexVMPage.swift"), encoding="utf-8").read()
start = 'static let html = #"""\n'
a = src.index(start) + len(start)
b = src.index('\n"""#', a)
html = src[a:b]
# ブラウザ版だけの足し物（iPad のページは変えない）: ログの表示の切り替え・狭い画面の並べ方・デモに戻るリンク
extra = open(os.path.join(root, "docs", "demo", "run-extra.html"), encoding="utf-8").read()
i = html.rindex("</body>")
html = html[:i] + extra + html[i:]
out = os.path.join(root, "docs", "demo", "run.html")
with open(out, "w", encoding="utf-8") as f:
    f.write(html + "\n")
print("wrote", out, b - a, "chars")
