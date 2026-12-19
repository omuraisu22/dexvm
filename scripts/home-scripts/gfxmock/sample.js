const fs=require('fs'); const mock=require('./mock.js');
const DexGfx = new Function(fs.readFileSync(process.argv[2],'utf8') + '\nreturn DexGfx;')();
const wins=new Map();
const g=new DexGfx({ windowCanvas:(id)=>{let c=wins.get(id); if(!c){c=new mock.Canvas(); wins.set(id,c);} return c;}, windowPlace(){}, blob:()=>null, fontUrl:()=>null, onImageReady(){}, onPresent(){}, onError:m=>console.log('ERR',m) });
g.run(fs.readFileSync(process.argv[3],'utf8'));
for (const [id,c] of wins) { const out=[]; for (const [fx,fy] of [[0.5,0.03],[0.1,0.3],[0.5,0.5],[0.9,0.7],[0.5,0.95],[0.5,0.15]]) { const x=Math.floor(fx*c.width), y=Math.floor(fy*c.height); const i=(y*c.width+x)*4; out.push(x+','+y+'='+[...c.data.slice(i,i+4)].map(v=>v.toString(16).padStart(2,'0')).join('')); } console.log('win',id,c.width+'x'+c.height,out.join(' ')); }
