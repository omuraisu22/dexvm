#!/usr/bin/env python3
# web/page.template.html（+ web/dexvm.js）→ app/DexVMPage.swift（ページを Swift の文字列として埋め込む）
import os, re
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(here)
web = os.path.join(root, 'web')
page = open(os.path.join(web, 'page.template.html'), encoding='utf-8').read()
page = re.sub(r'/\*@@([\w.]+)@@\*/', lambda m: open(os.path.join(web, m.group(1)), encoding='utf-8').read(), page)
assert '"""' not in page
out = '// このファイルは tools/mkpage.py が web/ から作ります（手で直さない）\n\nenum DexVMPage {\n    static let html = #"""\n' + page + '\n"""#\n}\n'
os.makedirs(os.path.join(root, 'app'), exist_ok=True)
open(os.path.join(root, 'app', 'DexVMPage.swift'), 'w', encoding='utf-8').write(out)
print('app/DexVMPage.swift', len(out), 'bytes')
