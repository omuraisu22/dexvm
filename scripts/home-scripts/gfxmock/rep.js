const fs=require('fs'); const mock=require('./mock.js');
const DexGfx = new Function(fs.readFileSync(process.argv[2],'utf8') + '\nreturn DexGfx;')();
global.DexGfx = DexGfx;
const wins=new Map();
const g=new DexGfx({ windowCanvas:(id)=>{let c=wins.get(id); if(!c){c=new mock.Canvas(); wins.set(id,c);} return c;}, windowPlace(){}, blob:()=>null, fontUrl:()=>null, onImageReady(){}, onPresent(){}, onError:m=>console.log('ERR',m) });
g.run(fs.readFileSync(process.argv[3],'utf8'));
console.log(g.report().join('\n'));
