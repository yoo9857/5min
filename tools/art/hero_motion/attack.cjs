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
 const weight={swordsman:1,knight:1.06,berserker:1.32,paladin:1.17,assassin:.76,lancer:1.16,
   mage:.77,priest:.72,warlock:.94,frost_witch:.8,druid:.86,pyromancer:1};
 const arm={bias:round(bias),weight:weight[id]};
 // Joint rotations in degrees. The lance draws back at the shoulder.
 const delivery={
  mage:[26,10], priest:[18,6], warlock:[23,9], frost_witch:[14,11],
  druid:[19,7], pyromancer:[17,8], lancer:[8,3],
 };
 const [lift,follow]=delivery[id]||[12,12];
 const clip=['mage','swordsman'].includes(id)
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

// Angles describe the visible edge, measured outwards from upright.
// Each row is side, diagonal, front. The wrist stays under the cheek.
// A short knife finishes close to the belt; the heavy heads travel farther.
const cuts={
 assassin:  {guard:[32,49,76],finish:[141,173,205],reach:80,drop:298},
 paladin:   {guard:[19,35,61],finish:[149,183,215],reach:87,drop:273},
 swordsman: {guard:[24,42,70],finish:[149,179,207]},
};

// Forearm angles are relative to an outward horizontal. The elbow is the
// shared pivot of the fist and blade. Only the viewing angle changes their
// apparent offset. Rows are profile, lower diagonal, front, upper diagonal, back.
const chops={
 knight:    {elbowY:[245,227,224,224,218],raise:-76,hit:[-5,6,19,-18,-33],finish:[47,52,55,37,24]},
 berserker: {elbowY:[221,222,226,222,218],raise:-83,hit:[3,15,27,-19,-34],finish:[57,58,58,41,27]},
};

function chop(id,d,track,restAngle){
 const style=chops[id],side=sideOf(d),[,guard,hit,follow,last]=track;
 const view=d==='up'?4:d.startsWith('up_')?3:d==='down'?2:d.startsWith('down_')?1:0;
 const [upper,lower]=require('./sleeves.cjs').lengths(id);
 const shoulderX=round((guard.shoulder[0]+hit.shoulder[0])/2)+side*(id==='berserker'?7:0);
 const y=style.elbowY[view], elbowX=shoulderX+side*upper;
 const bearing=[96,125,159,57,21][view];
 const pitch=style.hit[view];
 for(const [key,a] of [[guard,style.raise],[hit,pitch],[follow,style.finish[view]]]){
  const rad=a*Math.PI/180;
  key.forearm=a;
  key.shoulder=[shoulderX,y];
  key.main=[round(elbowX+side*lower*Math.cos(rad)),round(y+lower*Math.sin(rad))];
  key.deg=round(side*(bearing+a-pitch)-restAngle);
 }
 last.main=mix(follow.main,last.rest.main,.38);
 last.deg=round(follow.deg+(last.rest.deg-follow.deg)*.38);
}

function slash(id,d,track,durations,restAngle=0){
 // Keep one continuous angular velocity across impact, even with unequal key lengths.
 for(const [i,frame] of track.entries()){
  frame.slash=i===1||i===2?durations[i]/(durations[1]+durations[2]):0;
  if(i>=3)frame.return_lift=id==='swordsman'?27:id==='knight'?24:8;
 }
 if(chops[id])return chop(id,d,track,restAngle);
 const style=cuts[id],side=sideOf(d),view=d==='down'?2:d.startsWith('down_')?1:0;
 const [,guard,hit,follow,last]=track;
 const contact=[89,126,160][view];
 const angle=a=>round(side*a-restAngle);
 guard.deg=angle(style.guard[view]);
 hit.deg=angle(contact);
 follow.deg=angle(style.finish[view]);
 if(id==='swordsman'){
  // The original four-key swordsman has a separate 608 x 580 registration.
  guard.main=[304+side*[86,85,101][view],[381,374,387][view]];
  if(view===2)hit.main=[388,396];
  follow.main=[304+side*[65,50,15][view],[436,414,414][view]];
 }else{
  const outward=(x,y)=>[180+side*x,y];
  const offset=Math.abs(hit.shoulder[0]-180);
  const radius=Math.min(118,offset+style.reach);
  guard.main=outward([83,88,99][view],[230,229,240][view]);
  hit.main=outward([radius,radius-6,81][view],[251,260,267][view]);
  follow.main=outward([79,57,30][view],style.drop+(view===0?11:0));
  last.main=mix(follow.main,last.rest.main,.38);
  last.deg=round(follow.deg+(last.rest.deg-follow.deg)*.38);
 }
}

// Use the weapon-side arm throughout; the free hand balances the torso turn.
function portraitAttack(id,d,frames,idle,shoulders,durations,restAngle){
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
 if(chops[id]||(cuts[id]&&!d.includes('up')))return slash(id,d,frames,durations,restAngle);
 // Don't swing a knife through the face on the way up.
 // On frontal casts raise the hand only as far as the outside cheek.
 raised.main=mix(raised.main,hit.main,id==='assassin'?.36:.22);
 if(id==='assassin'&&d.includes('up'))raised.deg=round(raised.deg-side*49);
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
 const page=createCanvas(w*cols,h*rows.length),ctx=page.getContext('2d');
 const atlas={file:'attack.png',cell:[w,h],columns:cols,cells:{}};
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
   if(d.includes('up')||(id==='mage'&&['left','right','down_right'].includes(d)))f.arm_back=true;
   f.layer=d.includes('up')?'back':'front';
   f.tail='back';
   ctx.drawImage(c.canvas,w*i,h*r);
   atlas.cells[key]=r*cols+i;
   keys.push(key);
   track.push(f);
   result.poses[key]=f;
  }
  const start=track[0],hit=track[clip.hit],last=track.at(-1);
  timing(track,clip.durations,clip.hit);
  if(id==='mage'){
   last.main=mix(hit.main,idle.main,.58);
   last.deg=round(hit.deg+(idle.deg-hit.deg)*.58);
  }else if(d.includes('up')){
   const wind=track[1];
   if(d==='up_right')wind.deg=58;
   last.main=mix(last.main,idle.main,.55);
   last.deg=round(hit.deg+side*15);
  }else if(d==='down_left')hit.main=[198,412];
  Object.assign(start,endpoint(idle));
  last.rest=endpoint(idle);
  if(id==='swordsman'&&!d.includes('up'))slash(id,d,track,clip.durations);
  result.anims[name]={...clip,frames:keys};
 }
 fs.writeFileSync(path.join(dir,atlas.file),page.toBuffer('image/png'));
 return result;
}
module.exports={baseAttack,bakeLinks,portraitAttack};
