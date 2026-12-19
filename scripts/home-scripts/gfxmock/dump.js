// 画素を少し見る
const fs=require('fs'); const mock=require('./mock.js');
const DexGfx = new Function(fs.readFileSync(process.argv[2],'utf8') + '\nreturn DexGfx;')();
let cv; const g=new DexGfx({ windowCanvas:()=>cv||(cv=new mock.Canvas()), windowPlace(){}, blob:()=>null, fontUrl:()=>null, onImageReady(){}, onPresent(){} });
g.run(fs.readFileSync(process.argv[3],'utf8'));
for (const [x,y] of [[35,25],[45,35],[110,70],[55,45],[80,10],[115,75]]) { const i=(y*cv.width+x)*4; console.log(x,y,[...cv.data.slice(i,i+4)].join(',')); }
