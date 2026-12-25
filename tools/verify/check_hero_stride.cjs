// node tools/verify/check_hero_stride.cjs [knight ...] from the project root.
// Check the actual packed RGBA cells and the leg geometry before Godot import.
const fs=require('node:fs');
const {createHash}=require('node:crypto');
const {createCanvas,loadImage}=require('../../art/build/motion/node_modules/@napi-rs/canvas');
const {joint,travel}=require('../art/hero_motion/stride.cjs');
const {rows,root,round}=require('../art/hero_motion/sheets.cjs');
const read=path=>JSON.parse(fs.readFileSync(path,'utf8'));
const issues=[];
const expect=(condition,message)=>{ if(!condition)issues.push(message); };
const {abs,min,max,hypot,PI,cos,sin}=Math;
function skeleton(){
 const knees=[],ankles=[],slip=[];
 for(const stance of [20,21])for(const side of [-1,1]){
  let prev=joint(7,side,stance);
  for(let i=0;i<8;i++){
   const s=joint(i,side,stance);
   const distance=(a,b)=>hypot(...a.map((x,j)=>x-b[j]));
   const name='phase '+i+' side '+side;
   expect(abs(distance(s.hip,s.knee)-50)<.001&&abs(distance(s.knee,s.ankle)-50)<.001,name+' segment length');
   const knee=(s.flex-s.shin)*180/PI, ankle=(s.foot-s.shin)*180/PI;
   knees.push(knee);ankles.push(ankle);
   expect(knee>5&&knee<135&&abs(ankle)<45,name+' flexion');
   expect(s.hip[0]===s.knee[0]&&s.knee[0]===s.ankle[0],name+' knee outside forward plane');
   expect(max(abs(prev.foot-s.foot),abs(prev.shin-s.shin),abs(prev.flex-s.flex))<PI*.36,name+' discontinuity');
   if(s.phase===1||s.phase===2){
    const local=s.phase===1?-18:36;
    const contact=p=>p.ankle[1]+local*cos(p.foot)+18*sin(p.foot);
    const diff=abs(contact(s)+travel-contact(prev));
    slip.push(diff);
    expect(diff<2,name+' ground roll');
   }
   prev=s;
  }
 }
 const range=list=>[round(min(...list)),round(max(...list))];
 return {kneeDeg:range(knees),ankleDeg:range(ankles),rollErrorPx:round(max(...slip))};
}
function stats(data,w,h,hand){
 let x0=w,y0=h,x1=0,y1=0,ink=0,spill=0,grip=Infinity;
 const seen=new Uint8Array(w*h),queue=new Int32Array(w*h);
 const pieces=[];
 for(let i=0;i<seen.length;i++){
  if(data[4*i+3]<64)continue;
  const x=i%w,y=(i-x)/w;
  x0=min(x0,x);x1=max(x1,x);y0=min(y0,y);y1=max(y1,y);
  if(data[4*i+1]-max(data[4*i],data[4*i+2])>96)spill++;
  if(abs(hand[0]-x)<grip&&abs(hand[1]-y)<grip)grip=min(grip,hypot(hand[0]-x,hand[1]-y));
  ink++;
  if(seen[i])continue;
  let n=1;queue[0]=i;seen[i]=1;
  for(let j=0;j<n;j++){
   const k=queue[j];
   for(const step of [1,-1,w,-w,w-1,w+1,1-w,-w-1]){
    const p=k+step;
    if(!seen[p]&&data[4*p+3]>=64){seen[p]=1;queue[n++]=p;}
   }
  }
  pieces.push([n,x,y]);
 }
 pieces.sort((a,b)=>b[0]-a[0]);
 return {ink,spill,grip:round(grip),edge:min(x0,y0,w-1-x1,h-1-y1),bounds:[x0,y0,x1,y1],island:pieces[1]||[0]};
}
async function verify(id){
 const base=id==='mage'||id==='swordsman';
 const folder='art/sprites/'+(base?id+'_body/':'portrait_motion/'+id+'/');
 const meta=read(folder+(base?id+'_body':id)+'.json');
 const sheet=base?read(folder+'stride.json'):meta;
 const poses=base?sheet.poses:read(folder+'rig.json').frames;
 const {file,cell:[w,h],columns,cells,rects}=sheet.atlas;
 const source=await loadImage(folder+file);
 // Sheets are trimmed and repacked (tools/art/pack_sheets.py). Put every cell back on the grid first.
 const c=createCanvas(rects?columns*w:source.width,rects?Math.ceil(rects.length/columns)*h:source.height).getContext('2d');
 if(rects)rects.forEach((r,i)=>r&&c.drawImage(source,r[0],r[1],r[2],r[3],i%columns*w+r[4],Math.floor(i/columns)*h+r[5],r[2],r[3]));
 else c.drawImage(source,0,0);
 const summary={minBorder:Infinity,worstGrip:0,maxIsland:0,spill:0,maxGripJump:0};
 const hashes=new Set(),stances=new Set(),checked=new Set();
 for(const [k,slot] of Object.entries(cells)){
  if(checked.has(slot))continue;
  checked.add(slot);
  const r=Math.floor(slot/columns),col=slot%columns;
  const raw=c.getImageData(col*w,r*h,w,h).data;
  // The animated hand is on the glove layer. Check the socket on its torso.
  const hand=(poses[k].shoulder||poses[k].main).map((v,i)=>v*(i?h/meta.frame_h:w/meta.frame_w));
  const s=stats(raw,w,h,hand);
  const name=id+'/'+rows[r]+'/'+col;
  expect(s.ink>1000,name+' empty');
  expect(s.edge>=1,name+' border '+s.bounds);
  expect(s.island[0]<12,name+' island '+s.island);
  expect(s.spill<3,name+' green spill '+s.spill);
  expect(s.grip<(base?9:4),name+' missed grip '+s.grip);
  summary.spill+=s.spill;
  summary.maxIsland=max(summary.maxIsland,s.island[0]);
  summary.minBorder=min(summary.minBorder,s.edge);
  summary.worstGrip=max(summary.worstGrip,s.grip);
  if(base||(col>0&&col<=8))hashes.add(createHash('sha256').update(raw).digest('hex'));
  if(!base&&col===0)stances.add(createHash('sha256').update(raw).digest('hex'));
 }
 if(!base){
  expect(stances.size===8,id+' missing or duplicated idle');
  // The raised hand in the down-left windup is the free hand. Catch
  // registrations that jump across the body and back at impact.
  for(const d of ['down_left','down_right']){
   const suffix=d==='down_right'?'':'_'+d;
   for(const key of sheet.anims['attack'+suffix].frames){
    const x=poses[key].main[0]-meta.frame_w/2;
    expect(d==='down_left'?x<0:x>0,id+'/'+d+'/'+key+' crossed grip');
   }
  }
 }
 for(const d of rows){
  const clip=sheet.anims[d==='down_right'?'run':'run_'+d].frames;
  for(let i=0;i<8;i++){
   const a=poses[clip[i]].main,b=poses[clip[(i+1)%8]].main;
   const jump=hypot(a[0]-b[0],a[1]-b[1]);
   summary.maxGripJump=max(summary.maxGripJump,round(jump));
   expect(jump<meta.frame_h*.16,id+'/'+d+'/'+i+' hand jump '+round(jump));
  }
 }
 expect(hashes.size===64,id+' repeated drawing');
 return {...summary,poses:checked.size,run:hashes.size};
}
(async()=>{
 const ids=process.argv.slice(2);
 if(!ids.length)ids.push(...fs.readdirSync(root,{withFileTypes:true}).filter(d=>d.isDirectory()).map(d=>d.name));
 const result={geometry:skeleton(),sheets:{},issues};
 for(const id of ids)result.sheets[id]=await verify(id);
 console.log(result.geometry);console.table(result.sheets);
 console.log(issues.length+' issues');for(const message of issues.slice(0,35))console.log(message);
 fs.writeFileSync('art/build/motion/stride_check.json',JSON.stringify(result,null,2)+'\n');
 if(issues.length)process.exitCode=1;
})().catch(e=>{console.error(e);process.exitCode=1;});
