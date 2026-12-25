// The arm is articulated at render time. Art and joint registration stay in
// original frame coordinates, independent of either atlas' storage resolution.
const {loadImage,createCanvas}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {rows,round}=require('./sheets.cjs');
const fs=require('node:fs');
const path=require('node:path');
const sideOf=d=>d.includes('left')||d==='up'?-1:1;
const mix=(a,b,t)=>a.map((v,i)=>round(v+(b[i]-v)*t));
const endpoint=({main,deg,weapon_flip=false})=>({main,deg,weapon_flip});

// Normalize each side of the strike independently. Keys have unequal durations.
function timing(track,durations,hit){
 for(const [field,start,end] of [['windup',0,hit],['recovery',track.length-2,track.length]]){
  const total=durations.slice(start,end).reduce((a,b)=>a+b,0);
  let elapsed=0;
  for(let i=start;i<end;i++){
   track[i][field]=[elapsed/total,(elapsed+durations[i])/total];
   elapsed+=durations[i];
  }
 }
}

async function bakeLinks(id,dir,bias=0){
 const pair=await require('./sleeves.cjs').parts(id);
 const weight={lancer:1.16,mage:.77,priest:.72,warlock:.94,frost_witch:.8,druid:.86,pyromancer:1};
 const arm={bias:round(bias),weight:weight[id]};
 // Joint rotations in degrees. The lance draws back at the shoulder.
 const delivery={
  mage:[26,10], priest:[18,6], warlock:[23,9], frost_witch:[14,11],
  druid:[19,7], pyromancer:[17,8], lancer:[8,3],
 };
 const [lift,follow]=delivery[id]||[12,12];
 const clip=id==='mage'
    ? JSON.parse(fs.readFileSync(path.join(dir,id+'_body.json'))).anims.attack
    : require('./poses.cjs').styles[id];
 const hit=clip.hit??2;
 const sum=values=>values.reduce((a,b)=>a+b,0);
 const before=sum(clip.durations.slice(0,hit)),after=sum(clip.durations.slice(hit));
 // Shared by all directions. Start at the actual hit key, including its hold.
 const release=[0];
 let time=0;
 for(const duration of clip.durations.slice(hit))release.push((time+=duration)/after);
 Object.assign(arm,{lift,follow,hit,release,return_ratio:after/before});
 if(id==='lancer')arm.draw_back=18;
 for(const name of ['sleeve','glove']){
  const {canvas,start,end}=pair[name];
  if(end[0]<=start[0]||Math.abs(start[1]-end[1])>.1)throw Error(id+' '+name+' axis');
  arm[name]={start,end,size:[canvas.width,canvas.height]};
  const file=path.join(dir,name+'.png'), png=canvas.toBuffer('image/png');
  if(!fs.existsSync(file)||!fs.readFileSync(file).equals(png))fs.writeFileSync(file,png);
 }
 return arm;
}

// Use the weapon-side arm throughout; the free hand balances the torso turn.
function portraitAttack(id,d,frames,idle,shoulders,durations){
 timing(frames,durations,2);
 const side=sideOf(d), [wind,raised,hit,follow,returning]=frames;
 for(const [i,f] of frames.entries()){
  f.shoulder=shoulders[i===2||i===3?1:0];
  f.left=side<0;
  if(d.includes('up'))f.arm_back=true;
  else if(hit.tail_behind){
   f.behind=false;
   f.tail_behind=true;
  }
 }
 Object.assign(wind,endpoint(idle));
 returning.rest=endpoint(idle);
 // On frontal casts raise the hand only as far as the outside cheek.
 raised.main=mix(raised.main,hit.main,.22);
 follow.main=mix(hit.main,idle.main,.14);
 returning.main=mix(follow.main,idle.main,.5);
 returning.deg=round((follow.deg+idle.deg)*.5);
 if(id==='pyromancer')cast(d,frames,idle);
}

function cast(d,frames,idle){
 const side=sideOf(d),[,raised,hit,follow,returning]=frames;
 const back=d.includes('up');
 if(!back){
  hit.main[0]=round(hit.shoulder[0]+side*(d==='down'?69:84));
  hit.main[1]=round(hit.shoulder[1]+(d.startsWith('down')?12:-12));
 }
 raised.main=mix(idle.main,hit.main,.57);
 raised.main[1]=round(raised.main[1]-(back?19:27));
 raised.deg=round(idle.deg+(hit.deg-idle.deg)*.44);
 follow.main=mix(hit.main,idle.main,.24);
 follow.deg=round(hit.deg+(idle.deg-hit.deg)*.24);
 returning.main=mix(hit.main,idle.main,.73);
 returning.deg=round(hit.deg+(idle.deg-hit.deg)*.73);
 for(const f of frames){
  if(!back){
   f.shoulder=[round(f.shoulder[0]-side*6),round(f.shoulder[1]+9)];
   f.tail_overlap=38;
  }
 }
}

async function baseAttack(id,dir,meta,rig){
 const {strip,preload}=require('./base_arms.cjs');
 await preload(id);
 const fix=JSON.parse(fs.readFileSync(path.join(dir,'rig_fix.json'),'utf8')).frames;
 const pose=n=>({...rig.frames[n],...fix[n]});
 const w=meta.frame_w,h=meta.frame_h,cols=meta.anims.attack.frames.length;
 // 옛 그래픽 칩은 한 변 4096 까지만 받는다 → 세로가 넘지 않게 가로로 더 놓는다 (lint: texture-size)
 const cells=cols*rows.length,wide=Math.max(cols,Math.ceil(cells/Math.floor(4096/h)));
 const page=createCanvas(w*wide,h*Math.ceil(cells/wide)),ctx=page.getContext('2d');
 const atlas={file:'attack.png',cell:[w,h],columns:wide,cells:{}};
 const result={atlas,anims:{},poses:{},keep_head:[]};
 for(const [r,d] of rows.entries()){
  const name=d==='down_right'?'attack':'attack_'+d,clip=meta.anims[name];
  const idle=pose(meta.anims[name.replace('attack','idle')].frames[0]);
  const side=sideOf(d), keys=[];
  const track=[];
  for(const [i,n] of clip.frames.entries()){
   const f=pose(n), key=600+r*cols+i;
   if(meta.keep_head.includes(n))result.keep_head.push(key);
   const c=createCanvas(w,h).getContext('2d');
   c.drawImage(await loadImage(path.join(dir,'frame_'+String(n).padStart(2,'0')+'.png')),0,0);
   f.shoulder=strip(id,d,i,c,f);
   f.left=side<0;
   if(d.includes('up')||['left','right','down_right'].includes(d))f.arm_back=true;
   f.layer=d.includes('up')?'back':'front';
   f.tail='back';
   const slot=r*cols+i;
   ctx.drawImage(c.canvas,w*(slot%wide),h*Math.floor(slot/wide));
   atlas.cells[key]=slot;
   keys.push(key);
   track.push(f);
   result.poses[key]=f;
  }
  const start=track[0],hit=track[clip.hit],last=track.at(-1);
  timing(track,clip.durations,clip.hit);
  last.main=mix(hit.main,idle.main,.58);
  last.deg=round(hit.deg+(idle.deg-hit.deg)*.58);
  Object.assign(start,endpoint(idle));
  last.rest=endpoint(idle);
  result.anims[name]={...clip,frames:keys};
 }
 fs.writeFileSync(path.join(dir,atlas.file),page.toBuffer('image/png'));
 return result;
}
module.exports={baseAttack,bakeLinks,portraitAttack};
