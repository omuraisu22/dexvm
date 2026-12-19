#!/usr/bin/env python3
# 本物の WebView の部品の型（fwstubs.jar）から、何もしない既定の実装を作る → sysjar/src/dexvm/sys/webview/*Base.java
# DexVM は実装の無い抽象メソッドを呼ぶと AbstractMethodError になるので、全部のメソッドに何か返させる
import re, subprocess, os, sys
STUBS = '/home/user/tools/fwstubs.jar'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sysjar', 'src', 'dexvm', 'sys', 'webview')
def javap(c):
    r = subprocess.run(['javap', '-cp', STUBS, c], capture_output=True, text=True)
    return [l.strip() for l in r.stdout.splitlines() if l.strip().endswith(');')]
def split_params(s):
    out, depth, cur = [], 0, ''
    for ch in s:
        if ch == '<': depth += 1
        if ch == '>': depth -= 1
        if ch == ',' and depth == 0: out.append(cur.strip()); cur = ''
        else: cur += ch
    if cur.strip(): out.append(cur.strip())
    return out
def default(t):
    if t == 'void': return ''
    if t == 'boolean': return 'return false;'
    if t in ('int', 'long', 'short', 'byte', 'char'): return 'return 0;'
    if t in ('float', 'double'): return 'return 0;'
    return 'return null;'
def methods(c, only_abstract):
    res = []
    for l in javap(c):
        if 'static ' in l or l.startswith('default ') or ' default ' in l: continue
        if only_abstract and 'abstract' not in l: continue
        m = re.match(r'(?:public |protected )?(?:abstract )?(.+?) (\w+)\((.*)\)(?: throws .*)?;$', l)
        if not m: continue
        ret, name, ps = m.group(1), m.group(2), m.group(3)
        if name == c.split('.')[-1].split('$')[-1]: continue
        vis = 'protected' if l.startswith('protected') else 'public'
        res.append((vis, ret.replace('$', '.'), name, [p.replace('$', '.') for p in split_params(ps)]))
    return res
def gen(cls_name, header, sources):
    seen, body = set(), []
    for c, only_abs in sources:
        for vis, ret, name, ps in methods(c, only_abs):
            key = name + '(' + ','.join(re.sub(r'<.*>', '', p) for p in ps) + ')'
            if key in seen: continue
            seen.add(key)
            args = ', '.join(f'{p} p{i}' for i, p in enumerate(ps))
            body.append(f'    @Override {vis} {ret} {name}({args}) {{ {default(ret)} }}')
    src = 'package dexvm.sys.webview;\n\n// tools/genwv.py が作ります（手で直さない）\n@SuppressWarnings({"unchecked", "rawtypes", "deprecation"})\n' + header + ' {\n' + '\n'.join(body) + '\n}\n'
    open(os.path.join(OUT, cls_name + '.java'), 'w').write(src)
    print(cls_name, len(body))
gen('ProviderBase', 'public class ProviderBase implements android.webkit.WebViewProvider, android.webkit.WebViewProvider.ViewDelegate, android.webkit.WebViewProvider.ScrollDelegate',
    [('android.webkit.WebViewProvider', False), ('android.webkit.WebViewProvider$ViewDelegate', False), ('android.webkit.WebViewProvider$ScrollDelegate', False)])
gen('SettingsBase', 'public class SettingsBase extends android.webkit.WebSettings', [('android.webkit.WebSettings', True)])
gen('CookieBase', 'public class CookieBase extends android.webkit.CookieManager', [('android.webkit.CookieManager', True)])
gen('StaticsBase', 'public class StaticsBase implements android.webkit.WebViewFactoryProvider.Statics', [('android.webkit.WebViewFactoryProvider$Statics', False)])
gen('FactoryBase', 'public class FactoryBase implements android.webkit.WebViewFactoryProvider', [('android.webkit.WebViewFactoryProvider', False)])
gen('DatabaseBase', 'public class DatabaseBase extends android.webkit.WebViewDatabase', [('android.webkit.WebViewDatabase', True)])
gen('BackForwardBase', 'public class BackForwardBase extends android.webkit.WebBackForwardList', [('android.webkit.WebBackForwardList', True)])
gen('HistoryItemBase', 'public class HistoryItemBase extends android.webkit.WebHistoryItem', [('android.webkit.WebHistoryItem', True)])
