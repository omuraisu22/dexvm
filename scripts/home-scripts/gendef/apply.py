import re,os,sys
os.chdir(sys.argv[1])
d='src/dexvm/sys/defaults'
for f in sorted(os.listdir(d)):
    simple=f[:-len('Defaults.java')]
    body=open(os.path.join(d,f)).read()
    stub=re.search(r'extends (\S+) \{',body).group(1)
    short='.'.join(stub.split('.')[-2:])
    if simple=='WindowManagerServiceSession':
        p='src/dexvm/sys/WindowManagerService.java'; s=open(p).read()
        n=s.replace('class Session extends IWindowSession.Stub','class Session extends WindowManagerServiceSessionDefaults',1)
    else:
        p='src/dexvm/sys/%s.java'%simple; s=open(p).read()
        n=re.sub(r'(class %s extends )\S*Stub\b'%re.escape(simple), r'\g<1>%sDefaults'%simple, s, count=1)
    if n==s and 'extends %sDefaults'%simple not in s and 'Session extends WindowManagerServiceSessionDefaults' not in s: print('NOCHANGE',simple)
    open(p,'w').write(n)
