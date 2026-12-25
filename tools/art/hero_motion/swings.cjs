// Melee heroes whose attack arm is painted with the body (raw/hero_motion/<id>/swings.json + swing_<direction>.png).
// A cut-out sleeve and glove never looked like one arm: the fist sat on the weapon and the elbow broke. Each attack key is one
// whole cel here, and a copy of the fingers is laid over the weapon in every front view, also while standing and running.
const fs=require('node:fs');
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {root,round,cutout}=require('./sheets.cjs');
const CEL=512,KEYS=6;
// coil, wind-up, swing, hit, follow, recover. The first three last as long as the old wind-up of the same hero, so the hit lands on
// the same beat: the wind-up is held, the swing itself is one quick cel, and the weight settles a quarter longer after the hit.
const before=[.45,1.05,.4],after=[1.4,1.2,1.2],hit=3,SETTLE=1.246;
const sum=list=>list.reduce((a,b)=>a+b,0);
const spread=(list,total)=>list.map(v=>round(v*total/sum(list)));
const durations=(old,strike)=>[...spread(before,sum(old.slice(0,strike))),...spread(after,sum(old.slice(strike))*SETTLE)];
// While a cel is held the blade still settles: further back in the wind-up, onwards after the hit (degrees along the cut).
const SWAY=[0,-6,0,7,5,0];
const file=id=>root+id+'/swings.json';
const painted=id=>fs.existsSync(file(id));

async function load(id){
 const reg=JSON.parse(fs.readFileSync(file(id),'utf8')),cels={};
 for(const d of Object.keys(reg.dirs))cels[d]=cutout(await loadImage(root+id+'/swing_'+d+'.png'),{despill:true});
 return {...reg,cels};
}

// Draw cel k of direction d into a frame canvas. Returns the fist centre.
function draw(reg,d,k,ctx,w,h){
 const s=reg.zoom[d][k]/reg.unit,[dx,dy]=reg.shift[d][k],[x,y]=reg.dirs[d][k];
 ctx.imageSmoothingQuality='high';
 ctx.drawImage(reg.cels[d],k%3*CEL,Math.floor(k/3)*CEL,CEL,CEL,w/2-CEL/2*s+dx,h-reg.ground*s+dy,CEL*s,CEL*s);
 return [round(x+dx),round(y+dy)];
}

const wrap=a=>((a+180)%360+360)%360-180;
// Which way the cut turns on the screen, from the wind-up through the swing to the hit.
function sway(reg,d,k){
 const [,raise,swing,strike]=reg.blade[d];
 return Math.sign(wrap(swing-raise)+wrap(strike-swing))*SWAY[k];
}

// Fingers: a small round piece of each front-view cel around the fist, drawn in front of the weapon at run time.
class Fingers{
 constructor(radius,scale){
  this.r=radius*scale;this.scale=scale;this.size=Math.ceil(this.r)*2+4;this.items=[];
 }
 add(cell,main){
  const half=this.size/2,x=Math.round(main[0]*this.scale-half),y=Math.round(main[1]*this.scale-half);
  const c=createCanvas(this.size,this.size),g=c.getContext('2d');
  g.drawImage(cell,x,y,this.size,this.size,0,0,this.size,this.size);
  const cx=main[0]*this.scale-x,cy=main[1]*this.scale-y,mask=g.createRadialGradient(cx,cy,this.r-1.2,cx,cy,this.r+.6);
  mask.addColorStop(0,'#000f');mask.addColorStop(1,'#0000');
  g.globalCompositeOperation='destination-in';g.fillStyle=mask;g.fillRect(0,0,this.size,this.size);
  this.items.push(c);
  return {slot:this.items.length-1,center:[round((x+half)/this.scale),round((y+half)/this.scale)]};
 }
 page(columns=12){
  const out=createCanvas(columns*this.size,Math.ceil(this.items.length/columns)*this.size),g=out.getContext('2d');
  this.items.forEach((c,i)=>g.drawImage(c,i%columns*this.size,Math.floor(i/columns)*this.size));
  return {canvas:out,meta:{file:'fingers.png',size:this.size,columns,scale:round(1/this.scale)}};
 }
}
module.exports={painted,load,draw,sway,durations,hit,KEYS,Fingers};
