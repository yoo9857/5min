// Original swordsman and mage retain their head, arm, clothing and hand poses.
// Reconstruct the full gait from the original registered sprites at build time.
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {root,rows,extract,guide,round}=require('./sheets.cjs');
const {readJson,running,topLayer}=require('./directions.cjs');
const fs=require('fs');
const anim=d=>d==='down_right'?'run':'run_'+d;
async function buildBase(id,stamp,grids=false){
 const dir='art/sprites/'+id+'_body/',meta=readJson(dir+id+'_body.json'),rig=readJson(dir+'rig.json');
 const poses={},coords={};
 for(const d of rows){
  const numbers=meta.anims[anim(d)].frames;
  coords[d]=[];poses[d]=[];
  for(const n of numbers){
   const src=await loadImage(dir+'frame_'+n+'.png');
   const [part]=extract(src,false),k=200/part.img.height;
   const pose=rig.frames[n];
   const hand=[(pose.main[0]-part.x)*k+100,(pose.main[1]-part.top)*k];
   coords[d].push({hand,pose,k});
   poses[d].push(part.img);
  }
 }
 if(grids){guide(id,poses);return;}
 const reg=readJson(root+id+'/registration.json');
 const w=meta.frame_w,h=meta.frame_h,s=.5;
 const page=createCanvas(w*s*8,h*s*8),p=page.getContext('2d');
 const result={source_md5:stamp,anims:{},poses:{},keep_head:[],atlas:{file:'stride.png',cell:[w*s,h*s],columns:8,cells:{}}};
 result.travel_px=round(require('./stride.cjs').travel*reg.legScale);
 for(const [r,d] of rows.entries()){
  const indices=[];
  const topHeight=reg.height-(106-reg.hem)*reg.legScale;
  // The original down-left sword cutout runs through the trailing cape.
  // Reflect the opposite pose and its socket together; a half-cycle offset
  // keeps the same foot planted when the player changes direction.
  const mirror=id==='swordsman'&&d==='down_left';
  const src=mirror?'down_right':d;
  const tops=poses[src].map((img,k)=>topLayer(img,[...coords[src][k].hand,...reg[src][k]],topHeight));
  for(let i=0;i<8;i++){
   const idx=8*r+i,num=500+idx;
   const phase=mirror?(i+4)%8:i;
   const k=tops.length===8?phase:[0,1,1,2,2,3,3,0][phase];
   const frame=createCanvas(w,h),c=frame.getContext('2d');
   if(mirror){c.translate(w,0);c.scale(-1,1);}
   const main=running(c,tops[k],reg,id,src,phase,w/2,h-10);
   p.imageSmoothingQuality='high';p.drawImage(frame,i*w*s,r*h*s,w*s,h*s);
   indices.push(num);
   const pose={...coords[src][k].pose,main};
   if(mirror){pose.main[0]=round(w-main[0]);pose.deg=-pose.deg;}
   result.poses[num]=pose;
   const source=meta.anims[anim(src)].frames[k];
   if(!meta.keep_head.includes(source))throw Error(id+' '+source+' needs a separate head');
   result.keep_head.push(num);
   result.atlas.cells[num]=idx;
  }
  result.anims[anim(d)]={frames:indices,fps:reg.fps,loop:true};
 }
 fs.writeFileSync(dir+'stride.png',page.toBuffer('image/png'));
 const {bakeLinks,baseAttack}=require('./attack.cjs');
 if(require('./swings.cjs').painted(id))await require('./base_swings.cjs').pack(id,dir,meta,rig,result);
 else{
  result.arm=await bakeLinks(id,dir);
  result.attack=await baseAttack(id,dir,meta,rig);
 }
 result.keep_head.push(...result.attack.keep_head);
 delete result.attack.keep_head;
 fs.writeFileSync(dir+'stride.json',JSON.stringify(result,null,2)+'\n');
}
if(require.main===module)(async()=>{for(const id of process.argv.slice(2))await buildBase(id,'',true);})();
module.exports={buildBase};
