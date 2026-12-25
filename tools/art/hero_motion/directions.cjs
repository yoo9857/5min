// Pack registered hand-painted poses with a continuous eight-phase gait.
// Runtime units stay in the original rig space, even on a compact page.
const fs=require('fs');
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {read,rows,root,round,clean}=require('./sheets.cjs');
const swings=require('./swings.cjs');
const grips=require('./grips.cjs');
const stride=require('./stride.cjs');
const {styles}=require('./poses.cjs');
const cellCount=11;
const left=['left','up_left','down_left','up'];
const bearing={down:164,up:18,left:93,right:93,down_right:133,down_left:133,up_right:48,up_left:48};
const castBearing={down:159,up:19,left:86,right:86,down_right:124,down_left:124,up_right:48,up_left:48};
const longTail={lancer:169,warlock:141,druid:120,pyromancer:126};
const readJson=f=>JSON.parse(fs.readFileSync(f,'utf8'));
const xy=(p,x,y)=>[round(x+p[0]),round(y+p[1])];

function topLayer(img,config,helmet,widthScale=1){
 const [,,pivot,...edge]=config;
 if(edge.length<4||edge.length%2)throw Error('Hem needs at least two points');
 const bottom=edge.reduce((acc,y,i)=>i%2?Math.max(acc,y):acc,0);
 const scale=helmet/bottom;
 // Anchor the hip to the hem, never to the hair, shield or moving fist.
 const sub=createCanvas(580,440),ctx=sub.getContext('2d');
 ctx.translate(290-pivot*scale*widthScale,425-helmet);ctx.scale(scale*widthScale,scale);
 ctx.beginPath();ctx.moveTo(-100,-10);ctx.lineTo(-100,edge[1]);ctx.lineTo(edge[0]-8,edge[1]-1);
 for(let i=0;i<edge.length;i+=2)ctx.lineTo(edge[i],edge[i+1]);
 ctx.lineTo(edge.at(-2)+6,edge.at(-1)-5);ctx.lineTo(300,edge.at(-1)-5);ctx.lineTo(300,-10);ctx.closePath();
 ctx.clip();
 const width=img.width*200/img.height;
 ctx.drawImage(img,100-width/2,0,width,200);
 // Finish the short line where a raised knee covered the tunic in the reference.
 ctx.globalCompositeOperation='source-atop';ctx.strokeStyle='#311b1cbf';ctx.lineJoin='round';ctx.lineWidth=3.5;ctx.stroke();
 return {sub,hand:[(config[0]-pivot)*scale*widthScale,config[1]*scale-helmet],scale};
}

function running(ctx,top,reg,id,d,i,x,y,base=1){
 const legs=stride.render(id,d,i);
 const scale=base*(reg.legScale||1);
 const center=x+legs.sway*scale;
 y-=legs.clearance*scale;
 const bottom=y-(legs.y-legs.hipY-reg.hem)*scale;
 ctx.drawImage(legs.canvas,x-legs.x*scale,y-legs.y*scale,legs.canvas.width*scale,legs.canvas.height*scale);
 ctx.drawImage(top.sub,center-290*base,bottom-425*base,top.sub.width*base,top.sub.height*base);
 return xy([top.hand[0]*base,top.hand[1]*base],center,bottom);
}

function full(ctx,img,pose,height,x,y){
 const scale=height/200,width=img.width*200/img.height;
 ctx.drawImage(img,x+(100-width/2-pose[2])*scale,y-height,width*scale,height);
 return xy([(pose[0]-pose[2])*scale,(pose[1]-200)*scale],x,y);
}

function angles(id,d,rest,i){
 const side=left.includes(d)?-1:1;
 const st=styles[id], swing=Math.cos(Math.PI*i/4);
 let carry=id==='lancer'&&d.includes('up')?31:st.carry;
 if(id!=='berserker'&&(d==='up'||d==='down'))carry*=.73;
 const sway=3.8*swing+2.6*Math.sin(Math.PI*.5*i);
 // In profile the raised running fist passes just in front of the cheek.
 if(id==='berserker'&&(d==='left'||d==='right'))return round((carry+6+sway*.45)*side-rest);
 return round((carry+sway)*side-rest);
}

// Long staves stay in the registered fist. Only their angle is constrained
// when the low end would otherwise drag below the feet.
function carry(id,angle,rest,hand,floor){
 const tail=longTail[id];
 if(!tail)return angle;
 const upright=angle+rest;
 const limit=Math.acos(Math.min(1,Math.max(0,(floor-hand[1]-7)/tail)))*180/Math.PI;
 return Math.sign(upright)*Math.max(Math.abs(upright),limit)-rest;
}

function addPose(meta,rig,index,cell,main,deg,behind,weapon_flip,split=false){
 meta.atlas.cells[index]=cell;
 rig.frames[index]={main,deg:round(deg),behind,weapon_flip};
 if(split)rig.frames[index].tail_behind=true;
 return index;
}

async function pack(id,meta,rig,spec){
 const reg=readJson(root+id+'/registration.json');
 meta.travel_px=round(stride.travel*(reg.legScale||1));
 const sheets=await read(id);
 const [w,h]=[meta.frame_w,meta.frame_h],s=2/3;
 // Painted swings: six attack cels per direction instead of two bodies with a separate arm.
 const swing=swings.painted(id)?await swings.load(id):null,columns=swing?9+swings.KEYS:cellCount;
 const fingers=swing?new swings.Fingers(swing.fist,s):null;
 if(swing)for(const d of rows)sheets[d]=sheets[d].map(clean);
 const held=grips.painted(id)?await grips.load(id):null;
 if(held)for(const d of rows)for(const [k,hold] of held.holds[d].entries()){
  sheets[d][k]=grips.patch(held,d,k,sheets[d][k]);
  reg[d][k].splice(0,2,...hold.hand);
 }
 const atlas=meta.atlas={file:'directions.png',cell:[w*s,h*s],columns,cells:{}};
 const out=createCanvas(w*s*columns,h*s*8),page=out.getContext('2d');
 const {fps,durations}=styles[id];
 if(longTail[id])rig.held.split_tail=true;
 const sourceAngle=Math.atan2(spec.tip[0]-spec.grip[0],spec.grip[1]-spec.tip[1])*180/Math.PI;
 const original=rig.frames[0];
 rig.frames={0:original};
 // The display portrait is separate from all eight field stances.
 const anims={pose:{body:0,frames:[0],fps:1,loop:false}};
 let serial=1;
 for(const [row,d] of rows.entries()){
  const poses=reg[d],imgs=sheets[d],side=left.includes(d)?-1:1;
  // Reflect the artwork in hand space before turning it. Rotating alone
  // swaps the cutting edge and the back of an asymmetric axe on left views.
  const weaponFlip=side<0,rest=sourceAngle*side;
  const back=d.includes('up'),suffix=d==='down_right'?'':'_'+d;
  const n=row*columns;
  const start=()=>{
   const frame=createCanvas(w,h),ctx=frame.getContext('2d');
   ctx.imageSmoothingQuality='high';
   return ctx;
  };
  const store=(ctx,col)=>{
   page.imageSmoothingQuality='high';
   page.drawImage(ctx.canvas,col*w*s,row*h*s,w*s,h*s);
  };
  // In back views the weapon is behind the whole body, so the fist already covers it.
  const grasp=(key,ctx)=>{
   if(!fingers||back)return key;
   const cell=createCanvas(w*s,h*s),g=cell.getContext('2d');g.imageSmoothingQuality='high';g.drawImage(ctx.canvas,0,0,w*s,h*s);
   const {slot,center}=fingers.add(cell,rig.frames[key].main);
   rig.frames[key].fingers=[slot,...center];
   return key;
  };
  const pivot=w/2,floor=h-8;
  const ready=side*styles[id].idle;
  const stance=start();
  const hand=full(stance,imgs[0],poses[0],reg.height,pivot,floor);
  store(stance,0);
  const hold=held?held.holds[d]:null;
  const idle=grasp(addPose(meta,rig,serial++,n,hand,hold?hold[0].blade-rest:carry(id,ready-rest,rest,hand,floor),back,weaponFlip),stance);
  if(hold&&hold[0].depth)rig.frames[idle].depth=hold[0].depth;
  anims['idle'+suffix]={frames:[idle],fps:1,loop:true};
  const run=[];
  // Leave room for the highest airborne heel and the helmet plume.
  const upper=Math.min(reg.height,373)-(106-reg.hem)*(reg.legScale||1);
  const tops=poses.slice(1,5).map((p,k)=>topLayer(imgs[k+1],p,upper,reg.upperWidth?.[d]?.[k]));
  for(let i=0;i<8;i++){
   const ctx=start(), k=[0,1,1,2,2,3,3,0][i];
   const grip=running(ctx,tops[k],reg,id,d,i,pivot,floor);
   store(ctx,1+i);
   const deg=hold?hold[k+1].blade-rest:carry(id,angles(id,d,rest,i),rest,grip,floor);
   run.push(grasp(addPose(meta,rig,serial++,n+1+i,grip,deg,back,weaponFlip),ctx));
  }
  anims['run'+suffix]={frames:run,fps:reg.fps||16,loop:true};
  const attack=[];
  if(swing){
   for(let k=0;k<swings.KEYS;k++){
    const ctx=start(),main=swings.draw(swing,d,k,ctx,w,h);
    store(ctx,9+k);
    const key=addPose(meta,rig,serial++,n+9+k,main,swing.blade[d][k]-rest,back,weaponFlip);
    rig.frames[key].sway=swings.sway(swing,d,k);
    attack.push(grasp(key,ctx));
   }
   anims['attack'+suffix]={frames:attack,fps,durations:swings.durations(durations,2),hit:swings.hit,loop:false};
   continue;
  }
  const shoulders=[];
  for(const k of [5,6]){
   const ctx=start();
   // In the original lower-left windup the rear, empty hand is raised.
   // Bake the corresponding raised forward hand and its socket together.
   const reflected=k===5&&d==='down_left';
   const src=reflected?'down_right':d;
   if(reflected){ctx.translate(w,0);ctx.scale(-1,1);}
   const grip=full(ctx,sheets[src][k],reg[src][k],reg.height-(k===6?16:3),pivot,floor);
   if(reflected)grip[0]=round(w-grip[0]);
   ctx.resetTransform();
   shoulders.push(require('./portrait_arms.cjs').strip(id,d,k,ctx,{main:grip}));
   const aim=(id==='pyromancer'?castBearing:bearing)[d]*side;
   const windSide=side;
   const windup=id==='lancer'&&d.startsWith('down_')?20:styles[id].windup;
   const peak=k===5?windSide*windup:aim;
   store(ctx,k+4);
   let a=peak+(k===5?windSide*12:0),b=peak+(k===5?0:side*(id==='lancer'?3:15));
   if(k===5){
    // Low windups must respect the same floor as standing and running.
    a=carry(id,a,0,grip,floor);
    b=carry(id,b,0,grip,floor);
   }
   const split=!!longTail[id]&&!back;
   const behind=back;
   attack.push(addPose(meta,rig,serial++,n+k+4,grip,a-rest,behind,weaponFlip,split));
   attack.push(addPose(meta,rig,serial++,n+k+4,grip,b-rest,behind,weaponFlip,split));
  }
  attack.push(addPose(meta,rig,serial++,n+9,hand,ready-rest,back,weaponFlip));
  require('./attack.cjs').portraitAttack(id,d,attack.map(key=>rig.frames[key]),rig.frames[idle],shoulders,durations);
  anims['attack'+suffix]={frames:attack,fps,durations,hit:2,loop:false};
 }
 if(fingers){
  const {canvas,meta:sheet}=fingers.page();
  rig.drawn_arms=true;rig.fingers=sheet;out.fingers=canvas;
 }
 meta.anims=anims;meta.frame_count=serial;
 return out;
}
module.exports={pack,topLayer,running,full,readJson};

if(require.main===module)(async()=>{
 for(const id of process.argv.slice(2)){
  const dir='art/sprites/portrait_motion/'+id+'/';
  const spec={...require('./melee.json'),...require('./casters.json')}[id];
  const rig=readJson(dir+'rig.json'),meta=readJson(dir+id+'.json');
  const page=await pack(id,meta,rig,spec);
  const weapon=await loadImage(dir+'weapon.png');
  const [w,h]=meta.atlas.cell;
  // The held layer can extend well beyond the body atlas. Show that
  // overhang on the proof without letting it overwrite the adjacent pose.
  const pitch=496,step=416,dx=(pitch-w)/2,dy=88;
  const tile=createCanvas(cellCount*pitch,rows.length*step),ctx=tile.getContext('2d');
  ctx.fillStyle='#28374e';ctx.fillRect(0,0,tile.width,tile.height);
  const chart=createCanvas(tile.width/2,tile.height/2),preview=chart.getContext('2d');
  for(const r of rows.keys()){
   for(let i=0;i<11;i++){
    ctx.save();ctx.translate(i*pitch+dx,r*step+dy);
    const num=Object.entries(meta.atlas.cells).find(([key,v])=>v===r*11+i)?.[0];
    if(num){
     const {main,deg,behind,weapon_flip,tail_behind}=rig.frames[num];
     const body=()=>ctx.drawImage(page,i*w,r*h,w,h,0,0,w,h);
     const [gx,gy]=rig.held.grip;
     const draw=(y,end)=>{
      ctx.save();ctx.scale(2/3,2/3);ctx.translate(...main);ctx.rotate(deg*Math.PI/180);
      if(weapon_flip)ctx.scale(-1,1);
      ctx.drawImage(weapon,0,y,weapon.width,end-y,-gx,y-gy,weapon.width,end-y);ctx.restore();
     };
     if(behind||tail_behind)draw(tail_behind?gy:0,weapon.height);
     body();
     if(!behind)draw(0,tail_behind?gy:weapon.height);
    }
    ctx.fillStyle='#668093';ctx.fillRect(-dx,h-5,pitch,1);
    ctx.restore();
   }
  }
  preview.imageSmoothingQuality='high';preview.drawImage(tile,0,0,chart.width,chart.height);
  fs.writeFileSync('art/build/motion/'+id+'-check.png',chart.toBuffer('image/png'));
  fs.writeFileSync('art/build/motion/'+id+'-check-full.png',tile.toBuffer('image/png'));
 }
})()
