// 簡単な 2D canvas の真似（四角・画像のコピーだけ画素に描く。回転は無視）
class M { constructor(a=1,b=0,c=0,d=1,e=0,f=0){Object.assign(this,{a,b,c,d,e,f});}
  mul(o){return new M(this.a*o.a+this.c*o.b,this.b*o.a+this.d*o.b,this.a*o.c+this.c*o.d,this.b*o.c+this.d*o.d,this.a*o.e+this.c*o.f+this.e,this.b*o.e+this.d*o.f+this.f);} }
global.DOMMatrix = class extends M { constructor(arr){ super(...(arr||[1,0,0,1,0,0])); } };
let created = 0, maxAlive = 0;
class Ctx {
  constructor(cv){ this.cv=cv; this.m=new M(); this.st=[]; this.globalAlpha=1; this.fillStyle="#000"; this.clipR=null; }
  setTransform(a,b,c,d,e,f){ if (typeof a==='object') this.m=new M(a.a,a.b,a.c,a.d,a.e,a.f); else this.m=new M(a,b,c,d,e,f); }
  getTransform(){ const m=this.m; return new M(m.a,m.b,m.c,m.d,m.e,m.f); }
  transform(a,b,c,d,e,f){ this.m=this.m.mul(new M(a,b,c,d,e,f)); } translate(x,y){this.transform(1,0,0,1,x,y);} scale(x,y){this.transform(x,0,0,y,0,0);} rotate(){}
  save(){ this.st.push([this.m,this.globalAlpha,this.fillStyle,this.clipR,this.globalCompositeOperation]); }
  restore(){ const s=this.st.pop(); if(s) [this.m,this.globalAlpha,this.fillStyle,this.clipR,this.globalCompositeOperation]=s; }
  col(){ const m=/rgba\((\d+),(\d+),(\d+),([\d.]+)\)/.exec(String(this.fillStyle)); return m?[+m[1],+m[2],+m[3],Math.round(+m[4]*255)]:[0,0,0,255]; }
  px(x,y,c){ const W=this.cv.width,H=this.cv.height; if(x<0||y<0||x>=W||y>=H) return; if(this.clipR){const r=this.clipR; if(x<r[0]||y<r[1]||x>=r[2]||y>=r[3]) return;} const i=(y*W+x)*4, d=this.cv.data; const a=c[3]/255*this.globalAlpha; for(let k=0;k<3;k++) d[i+k]=Math.round(d[i+k]*(1-a)+c[k]*a); d[i+3]=Math.min(255,Math.round(d[i+3]*(1-a)+255*a)); }
  rect(x,y,w,h){ const m=this.m; const xa=m.a*x+m.e, ya=m.d*y+m.f, xb=m.a*(x+w)+m.e, yb=m.d*(y+h)+m.f; return [Math.round(Math.min(xa,xb)),Math.round(Math.min(ya,yb)),Math.round(Math.max(xa,xb)),Math.round(Math.max(ya,yb))]; }
  fillRect(x,y,w,h){ const [x0,y0,x1,y1]=this.rect(x,y,w,h), c=this.col(); for(let yy=y0;yy<y1;yy++) for(let xx=x0;xx<x1;xx++) this.px(xx,yy,c); }
  clearRect(x,y,w,h){ const [x0,y0,x1,y1]=this.rect(x,y,w,h); const W=this.cv.width,H=this.cv.height; for(let yy=Math.max(0,y0);yy<Math.min(H,y1);yy++) for(let xx=Math.max(0,x0);xx<Math.min(W,x1);xx++) this.cv.data.fill(0,(yy*W+xx)*4,(yy*W+xx)*4+4); }
  fill(p){ if (p && p.bb) { const [x,y,w,h]=p.bb; this.fillRect(x,y,w,h); } }
  stroke(){} fillText(){} strokeText(){} measureText(t){return {width:String(t).length*8};} beginPath(){} moveTo(){} lineTo(){} closePath(){} arc(){} ellipse(){}
  clip(p){ if (p && p.bb && !p.multi) { const r=this.rect(...p.bb); this.clipR = this.clipR? [Math.max(r[0],this.clipR[0]),Math.max(r[1],this.clipR[1]),Math.min(r[2],this.clipR[2]),Math.min(r[3],this.clipR[3])]:r; } }
  createLinearGradient(){return {addColorStop(){}};} createRadialGradient(){return {addColorStop(){}};} createPattern(){return null;} createConicGradient(){return {addColorStop(){}};}
  setLineDash(){} getImageData(x,y,w,h){ return {data:new Uint8ClampedArray(w*h*4)}; } putImageData(){}
  drawImage(src, ...a){ let sx=0,sy=0,sw=src.width,sh=src.height,dx,dy,dw,dh; if(a.length===2){[dx,dy]=a;dw=sw;dh=sh;} else if(a.length===4){[dx,dy,dw,dh]=a;} else [sx,sy,sw,sh,dx,dy,dw,dh]=a;
    if(!src.data) return; const m=this.m; const ox=Math.round(m.a*dx+m.e), oy=Math.round(m.d*dy+m.f);
    if (Math.abs(m.a-1)>1e-6||Math.abs(m.d-1)>1e-6||dw!==sw||dh!==sh) return; // 拡大は無視
    for(let y=0;y<sh;y++) for(let x=0;x<sw;x++){ const i=((sy+y)*src.width+(sx+x))*4, d=src.data; if(!d[i+3]) continue; const saved=this.fillStyle; this.fillStyle=`rgba(${d[i]},${d[i+1]},${d[i+2]},${d[i+3]/255})`; this.px(ox+x,oy+y,this.col()); this.fillStyle=saved; } }
}
class Canvas { constructor(){ this._w=1; this._h=1; this.data=new Uint8ClampedArray(4); this.style={}; this.dataset={}; created++; }
  get width(){return this._w;} set width(v){this._w=v|0; this.reset();} get height(){return this._h;} set height(v){this._h=v|0; this.reset();}
  reset(){ this.data=new Uint8ClampedArray(Math.max(1,this._w*this._h*4)); this._ctx=null; }
  getContext(){ return this._ctx || (this._ctx=new Ctx(this)); } }
global.Path2D = class { constructor(d){ this.bb=null; this.multi=false; } rect(x,y,w,h){ if(this.bb) this.multi=true; this.bb=[x,y,w,h]; } addPath(){this.multi=true;} moveTo(){} lineTo(){} bezierCurveTo(){} quadraticCurveTo(){} closePath(){} arc(){} ellipse(){} roundRect(x,y,w,h){ this.rect(x,y,w,h);} };
global.document = { createElement: () => new Canvas(), fonts: { add(){} } };
global.FontFace = class { constructor(){} load(){ return new Promise(()=>{}); } };
global.Image = class {};
module.exports = { Canvas, stats: () => ({ created }) };
