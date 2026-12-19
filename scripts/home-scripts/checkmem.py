# 包む前の確認: wasm の求めるメモリの上限と DexVMPage.swift で作るメモリが合っているか
import re, sys, subprocess
page, single, mt = sys.argv[1:4]
src = open(page).read()
sys.path.insert(0, '/home/user/scripts'); from wasmmem import mem
ok = True
for path, shared in ((single, False), (mt, True)):
    _, _, _, mn, mx, sh = mem(path)
    pat = r'new WebAssembly\.Memory\(\{\s*initial:\s*(\d+),\s*maximum:\s*(\d+)' + (r',\s*shared:\s*true' if shared else r'\s*\}')
    m = re.search(pat, src)
    pi, pm = int(m.group(1)), int(m.group(2))
    good = sh == shared and pi >= mn and pm <= (mx or 65536) and pm >= pi
    print(f"{path}: wasm min {mn} max {mx} shared {sh} / page initial {pi} max {pm} -> {'OK' if good else 'NG'}")
    ok &= good
sys.exit(0 if ok else 1)
