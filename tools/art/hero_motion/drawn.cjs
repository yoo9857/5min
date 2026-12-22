// Heroes whose attack keeps the painted arm (registration.json has "sheets"). One sheet per state instead of axes/diagonals.
// The cut sleeve + fist links of attack.cjs read as a broken arm on a wide sleeve, so each attack key is a whole drawn cel with the
// weapon square in the painted fist. The rig then has no "arm" block and the runtime plays the keys as they are.
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {extract,rows,root,round}=require('./sheets.cjs');
const {topLayer,running,full,readJson}=require('./directions.cjs');
const stride=require('./stride.cjs');
const columns=11, shrink=2/3;
const sideOf=d=>d.includes('left')||d==='up'?-1:1;

// None of these costumes is green: clear every trace of the key, also between hair strands.
function despill(img){
 const c=createCanvas(img.width,img.height).getContext('2d');c.drawImage(img,0,0);
 const data=c.getImageData(0,0,img.width,img.height),p=data.data;
 for(let i=0;i<p.length;i+=4){
  if(p[i+3]<40){p[i+3]=0;continue;}
  p[i+1]=Math.min(p[i+1],Math.max(p[i],p[i+2]));
  if(p[i]<130&&p[i+1]>p[i]*.8&&p[i+1]>p[i+2]+12){p[i]=58;p[i+1]=34;p[i+2]=30;}
 }
 c.putImageData(data,0,0);return c.canvas;
}

async function read(id,reg){
 const out={};
 for(const [file,count] of Object.entries(reg.sheets)){
  const parts=extract(await loadImage(root+id+'/'+file));
  if(parts.length!==4*count)throw Error(id+'/'+file+' expected '+4*count+' figures, got '+parts.length);
  out[file]=Array.from({length:count},(_,r)=>parts.slice(4*r,4*r+4).sort((a,b)=>a.x-b.x).map(p=>despill(p.img)));
 }
 return out;
}

// One pixel scale for all cels of a direction (the head must not pulse), crown on one line.
function torso(img,config,upper,k,tip=0){
 const bottom=Math.max(...config.slice(3).filter((_,i)=>i%2)), unit=k*img.height/200, tall=bottom*unit;
 const t=topLayer(img,config,tall), shift=tall-upper-tip*k;
 const sub=createCanvas(580,440);sub.getContext('2d').drawImage(t.sub,0,shift);
 return {sub,hand:[t.hand[0],t.hand[1]+shift],unit,pivot:config[2],top:upper+tip*k};
}

// A long skirt stays closed: cloth and hem behind the place where the drawing lifts it off the knee.
function closeSkirt(t,hem){
 const c=createCanvas(580,440),x=c.getContext('2d'),X=v=>290+(v-t.pivot)*t.unit,Y=v=>425-t.top+v*t.unit,end=hem.at(-1);
 const line=dy=>{
  x.moveTo(X(hem[0][0]),Y(hem[0][1])+dy);
  for(let i=1;i<hem.length-1;i++){
   const [p,q]=[hem[i],hem[i+1]],last=i===hem.length-2;
   x.quadraticCurveTo(X(p[0]),Y(p[1])+dy,X(last?q[0]:(p[0]+q[0])/2),Y(last?q[1]:(p[1]+q[1])/2)+dy);
  }
 };
 const g=x.createLinearGradient(0,Y(133),0,Y(160));
 g.addColorStop(0,'#1c1d38');g.addColorStop(.45,'#2a2f57');g.addColorStop(1,'#343b6b');
 x.beginPath();line(0);x.lineTo(X(end[0]),Y(130));x.lineTo(X(hem[0][0]),Y(130));x.closePath();x.fillStyle=g;x.fill();
 x.lineCap='round';
 for(const [dy,w,color] of [[0,9,'#31191a'],[-3.2,5,'#b87a35'],[-3.8,3,'#e0a552']]){x.beginPath();line(dy);x.lineWidth=w;x.strokeStyle=color;x.stroke();}
 x.lineWidth=1.6;x.strokeStyle='#1c1d3899';
 for(const f of [.36,.66]){const v=hem[0][0]+(end[0]-hem[0][0])*f;x.beginPath();x.moveTo(X(v),Y(136));x.lineTo(X(v+.8),Y(153));x.stroke();}
 x.drawImage(t.sub,0,0);t.sub=c;
}

async function pack(id,meta,rig,spec){
 const reg=readJson(root+id+'/registration.json'), sheets=await read(id,reg);
 const [w,h]=[meta.frame_w,meta.frame_h],pivot=w/2,floor=h-8;
 meta.travel_px=round(stride.travel*reg.legScale);
 const atlas=meta.atlas={file:'directions.png',cell:[w*shrink,h*shrink],columns,cells:{}};
 const out=createCanvas(w*shrink*columns,h*shrink*8),page=out.getContext('2d');page.imageSmoothingQuality='high';
 const bias=Math.atan2(spec.tip[0]-spec.grip[0],spec.grip[1]-spec.tip[1])*180/Math.PI;
 rig.frames={0:rig.frames[0]};rig.drawn_arms=true;
 const anims={pose:{body:0,frames:[0],fps:1,loop:false}};
 let serial=1;
 for(const [row,d] of rows.entries()){
  const e=reg.dirs[d],side=sideOf(d),behind=d.includes('up'),suffix=d==='down_right'?'':'_'+d,base=row*columns;
  const start=()=>{const c=createCanvas(w,h).getContext('2d');c.imageSmoothingQuality='high';return c;};
  const store=(c,col)=>page.drawImage(c.canvas,col*w*shrink,row*h*shrink,w*shrink,h*shrink);
  const add=(col,main,upright)=>{
   atlas.cells[serial]=base+col;
   rig.frames[serial]={main:main.map(round),deg:round((upright-bias)*side),behind,weapon_flip:side<0};
   return serial++;
  };
  const still=sheets[e.idle.sheet][e.idle.cel>>2][e.idle.cel&3], rest=start();
  const ready=full(rest,still,e.idle.pose,reg.height*still.height/(still.height-e.idle.bow_tip),pivot,floor);
  store(rest,0);
  anims['idle'+suffix]={frames:[add(0,ready,e.carry[0])],fps:1,loop:true};
  const upper=e.run.crown-(106-reg.hem)*reg.legScale;
  const tops=e.run.cels.map((config,i)=>torso(sheets[e.run.sheet][e.run.row][i],config,upper,e.run.k,e.run.bow_tip?.[i]));
  for(const [i,hem] of Object.entries(e.run.gap||{}))closeSkirt(tops[i],hem);
  const run=[];
  for(let i=0;i<8;i++){
   const c=start(),hand=running(c,tops[e.run.order[i]],reg,id,d,i,pivot,floor);
   store(c,1+i);
   run.push(add(1+i,hand,e.carry[1]+3.8*Math.cos(Math.PI*i/4)+2.6*Math.sin(Math.PI*.5*i)));
  }
  anims['run'+suffix]={frames:run,fps:reg.fps,loop:true};
  const hands={ready};
  for(const [col,name,r] of [[9,'raise',0],[10,'strike',1]]){
   const img=sheets[e.attack.sheet][r][e.attack.cel],c=start(),shift=e.attack.keys.find(k=>k[1]===name)[3]*side;
   hands[name]=full(c,img,e.attack[name],img.height*e.attack.k,pivot+shift,floor);
   store(c,col);
  }
  const cols={raise:9,strike:10,ready:0};
  anims['attack'+suffix]={frames:e.attack.keys.map(([,name,deg])=>add(cols[name],hands[name],deg)),fps:reg.fps,
   durations:e.attack.keys.map(k=>k[0]),hit:e.attack.keys.findIndex(k=>k[1]==='strike'),loop:false};
 }
 meta.anims=anims;meta.frame_count=serial;
 return out;
}
module.exports={pack,isDrawn:id=>!!readJson(root+id+'/registration.json').sheets};
