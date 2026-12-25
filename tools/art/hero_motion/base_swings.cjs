// Painted swings for a hero that keeps the original body set (base.cjs, now the swordsman).
// Standing and attack cels share attack.png. The original running art already grips its sword, so it stays as it is.
const fs=require('node:fs');
const path=require('node:path');
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {rows}=require('./sheets.cjs');
const swings=require('./swings.cjs');
const grips=require('./grips.cjs');
const SCALE=.75,FIRST=600,WIDE=8;
const named=(motion,d)=>d==='down_right'?motion:motion+'_'+d;

async function pack(id,dir,meta,rig,result){
 const swing=await swings.load(id),held=grips.painted(id)?await grips.load(id):null;
 const fix=JSON.parse(fs.readFileSync(path.join(dir,'rig_fix.json'),'utf8')).frames;
 const [w,h]=[meta.frame_w,meta.frame_h],cell=[w*SCALE,h*SCALE],columns=1+swings.KEYS;
 const page=createCanvas(cell[0]*WIDE,cell[1]*Math.ceil(columns*rows.length/WIDE)),p=page.getContext('2d');
 p.imageSmoothingQuality='high';
 const fingers=new swings.Fingers(swing.fist,SCALE);
 const attack={atlas:{file:'attack.png',cell,columns:WIDE,cells:{}},anims:{},poses:{},keep_head:[]};
 const start=()=>{const c=createCanvas(w,h).getContext('2d');c.imageSmoothingQuality='high';return c;};
 // The body hides the weapon in back views, so only front views need fingers in front of it.
 const grasp=(ctx,pose,back)=>{
  if(back)return;
  const small=createCanvas(...cell),c=small.getContext('2d');c.imageSmoothingQuality='high';c.drawImage(ctx.canvas,0,0,...cell);
  const {slot,center}=fingers.add(small,pose.main);
  pose.fingers=[slot,...center];
 };
 for(const [r,d] of rows.entries()){
  const back=d.includes('up'),layer=back?'back':'front';
  const add=(k,ctx,pose,whole=true)=>{
   const key=FIRST+r*columns+k,slot=r*columns+k;
   p.drawImage(ctx.canvas,slot%WIDE*cell[0],Math.floor(slot/WIDE)*cell[1],...cell);
   if(whole)grasp(ctx,pose,back);
   attack.atlas.cells[key]=slot;attack.poses[key]=pose;
   if(k||meta.keep_head.includes(meta.anims[named('idle',d)].frames[0]))attack.keep_head.push(key);
   return key;
  };
  const still=meta.anims[named('idle',d)],n=still.frames[0],ctx=start();
  const pose={...rig.frames[n],...fix[n]},hold=held?.holds[d][0];
  ctx.drawImage(await loadImage(path.join(dir,'frame_'+String(n).padStart(2,'0')+'.png')),0,0);
  if(hold){
   Object.assign(pose,{main:hold.hand,deg:hold.blade,layer,tail:layer});
   if(hold.depth)pose.depth=hold.depth;
   grips.stamp(held,d,0,ctx,hold);
  }
  attack.anims[named('idle',d)]={...still,frames:[add(0,ctx,pose,!!hold)]};
  const keys=[];
  for(let k=0;k<swings.KEYS;k++){
   const c=start(),main=swings.draw(swing,d,k,c,w,h);
   keys.push(add(1+k,c,{main,deg:swing.blade[d][k],sway:swings.sway(swing,d,k),layer,tail:layer}));
  }
  const old=meta.anims.attack;
  attack.anims[named('attack',d)]={frames:keys,fps:old.fps,durations:swings.durations(old.durations,old.hit),hit:swings.hit,loop:false};
 }
 // The lines drawn over the running poses: the fist keeps its place, only the sword turns.
 if(held)for(const d of rows)for(const [i,num] of result.anims[named('run',d)].frames.entries()){
  const hold=held.holds[d][1+[0,1,1,2,2,3,3,0][i]];
  if(hold)result.poses[num].deg=hold.blade;
 }
 fs.writeFileSync(path.join(dir,'attack.png'),page.toBuffer('image/png'));
 const {canvas,meta:sheet}=fingers.page();
 fs.writeFileSync(path.join(dir,'fingers.png'),canvas.toBuffer('image/png'));
 Object.assign(result,{attack,fingers:sheet,drawn_arms:true});
}
module.exports={pack};
