// Render poses from our rig for use as layout references in the directional sheets.
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const fs=require('fs');
const root='art/sprites/';
const groups=[['down','up','left','right'], ['down_right','down_left','up_left','up_right']];
async function template(hero,dirs,name,poses){
 const dir=root+hero+'_body/';
 const d=JSON.parse(fs.readFileSync(dir+hero+'_body.json'));
 const rig=JSON.parse(fs.readFileSync(dir+'rig.json'));
 const cell=288;
 const out=createCanvas(poses.length*cell,dirs.length*cell);
 const ctx=out.getContext('2d'); ctx.fillStyle='#00ff00';ctx.fillRect(0,0,out.width,out.height);
 for(let row=0;row<dirs.length;row++){
  for(let col=0;col<poses.length;col++){
   const [motion,frame]=poses[col];
   const num=d.anims[motion+(dirs[row]=='down_right'?'':'_'+dirs[row])].frames[frame];
   const sprite=await loadImage(dir+'frame_'+String(num).padStart(2,'0')+'.png');
   const scale=cell*.9/(d.frame_h-d.pad[1]);
   ctx.save();
   ctx.translate((col+.5)*cell,(row+.94)*cell);ctx.scale(scale,scale);ctx.translate(-d.frame_w*.5,-d.frame_h);
   ctx.drawImage(sprite,0,0);
   let head=rig.frames[num]?.head;
   if(head){
    const h=rig.heads[head.variant];
    ctx.save();ctx.translate(...head.main);ctx.rotate(head.deg*Math.PI/180);ctx.scale(head.scale,head.scale);
    ctx.drawImage(await loadImage(dir+h.file),-h.anchor[0],-h.anchor[1]);ctx.restore();
    if(head.over)ctx.drawImage(await loadImage(dir+head.over),0,0);
   }
   ctx.restore();
  }
 }
 fs.writeFileSync('art/build/motion/'+hero+'-'+name+'.png',out.toBuffer('image/png'));
}
(async()=>{
 for(const r of [0,1]){
  const run=[0,1,2,3].map(i=>['run',i]);
  await template('mage',groups[r],'pass'+r,[['idle',0],...run,['attack',0],['attack',1]]);
 }
 const run=[0,2,4,6].map(i=>['run',i]);
 await template('swordsman',groups[0],'main0',[['idle',0],...run,['attack',0],['attack',2]]);
})()
