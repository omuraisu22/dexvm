import sys, collections
d = open(sys.argv[1], encoding='utf-8', errors='replace').read()
ops = d.split('\x1e')
cur = None; cnt = collections.Counter(); texts = collections.defaultdict(list); kinds = collections.defaultdict(collections.Counter)
for o in ops:
    p = o.split('\x1f')
    if p[0] == 'T': cur = p[1]
    if p[0] == 'P': print('P', p[1:]); 
    if p[0] == 'W': print('W', p[1:])
    kinds[cur][p[0]] += 1
    if p[0] == 'g':
        t = ''.join(x.split(' ')[-1] if x.split(' ') else '' for x in p[4].split('\x1d')) if len(p) > 4 else ''
        texts[cur].append(p[4][:0] if False else ''.join(seg.rsplit(' ', 1)[-1] for seg in p[4].split('\x1d')))
for k in kinds: print(k, dict(kinds[k].most_common(15))); print('  text:', [t[:40] for t in texts[k][:25]])
