// 使い方: node run.js frame.txt out.png
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const [,, frame, out] = process.argv;
const gfxjs = fs.readFileSync('/home/user/android-emu-project/android-emu/dexvm/web/gfx.js', 'utf8');
const ops = fs.readFileSync(frame, 'utf8');
const dir = path.dirname(frame), base = path.basename(frame);
const blobs = {};
for (const f of fs.readdirSync(dir)) if (f.startsWith(base + '.blob.')) blobs[f.slice(base.length + 6)] = fs.readFileSync(path.join(dir, f)).toString('base64');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 411, height: 891 }, deviceScaleFactor: 1 });
  p.on('console', m => console.log('page:', m.text()));
  await p.route('http://fonts.local/**', r => {
    const n = decodeURIComponent(r.request().url().split('/').pop());
    if (n === 'index.html') return r.fulfill({ body: '<html></html>', contentType: 'text/html' });
    r.fulfill({ body: fs.readFileSync('/home/user/images/fonts/' + n), contentType: 'font/ttf', headers: { 'Access-Control-Allow-Origin': '*' } });
  });
  await p.goto('http://fonts.local/index.html');
  await p.setContent('<body style="margin:0;background:#888"><canvas id=w style="width:411px"></canvas></body>');
  await p.addScriptTag({ content: gfxjs });
  await p.evaluate(async ([ops, blobs]) => {
    const key = k => k.replace(/[#\/]/g, '_');
    let ready = [];
    const g = new DexGfx({
      windowCanvas: () => document.getElementById('w'),
      blob: k => { const s = blobs[key(k)]; if (!s) return null; return Uint8Array.from(atob(s), c => c.charCodeAt(0)); },
      fontUrl: p => 'http://fonts.local/' + encodeURIComponent(p.split('/').pop()),
      onImageReady: () => {}, onPresent: () => {},
    });
    g.run(ops);
    await Promise.all([...g.fonts.values()].map(f => f.promise).filter(x => x));
    g.surfaces.clear(); g.run(ops);   // フォントが読めてから描き直す
  }, [ops, blobs]);
  await p.screenshot({ path: out, fullPage: true });
  await b.close();
})();
