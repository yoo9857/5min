// The hand that holds the sword while the hero stands and runs (raw/hero_motion/<id>/grips.json + grip_<direction>.png).
// The first art had an empty punching fist in every cel, so the sword only touched it and the thumb pointed elsewhere. The blade
// angles come from lines the owner of the game drew over each picture; the hand was then repainted around a rod at that angle.
// Only a round patch around the fist is taken from the new picture: the body stays the original art.
const fs=require('node:fs');
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {root,cutout}=require('./sheets.cjs');
const CEL=512,PAD=60,SOFT=4;
const file=id=>root+id+'/grips.json';
const painted=id=>fs.existsSync(file(id));

async function load(id){
 const reg=JSON.parse(fs.readFileSync(file(id),'utf8')),cels={};
 for(const d of Object.keys(reg.holds))if(fs.existsSync(root+id+'/grip_'+d+'.png'))cels[d]=cutout(await loadImage(root+id+'/grip_'+d+'.png'),{despill:true});
 return {...reg,cels};
}

function round_mask(ctx,x,y,r,mode){
 const g=ctx.createRadialGradient(x,y,Math.max(0,r-SOFT),x,y,r+SOFT);
 g.addColorStop(0,'#000f');g.addColorStop(1,'#0000');
 ctx.globalCompositeOperation=mode;ctx.fillStyle=g;ctx.fillRect(0,0,ctx.canvas.width,ctx.canvas.height);
 ctx.globalCompositeOperation='source-over';
}

// Pose k (0 stands, 1-4 run) with the repainted hand. Poses are 200 units tall and centred on x = 100, whatever their width.
function patch(reg,d,k,img){
 if(!reg.cels[d])return img;
 const {hand:[x,y],reach}=reg.holds[d][k],z=reg.unit,width=img.width*200/img.height,[ax,ay]=reg.at[d][k],left=100-width/2-PAD;
 const layer=()=>{const c=createCanvas(Math.round((width+2*PAD)*z),Math.round(200*z)).getContext('2d');c.imageSmoothingQuality='high';return c;};
 const body=layer(),hand=layer(),cx=(x-left)*z,cy=y*z;
 body.drawImage(img,PAD*z,0,width*z,200*z);round_mask(body,cx,cy,reach*z,'destination-out');
 hand.drawImage(reg.cels[d],k%3*CEL,Math.floor(k/3)*CEL,CEL,CEL,-ax-left*z,-ay,CEL,CEL);round_mask(hand,cx,cy,reach*z,'destination-in');
 body.globalCompositeOperation='lighter';body.drawImage(hand.canvas,0,0);
 return body.canvas;
}
// The same patch on a full frame of the original body set (base_swings.cjs). at = where the frame starts in its cel.
function stamp(reg,d,k,ctx,hold){
 if(!reg.cels[d])return;
 const {width,height}=ctx.canvas,[x,y]=hold.hand,z=reg.unit,[ax,ay]=reg.at[d][k];
 const hand=createCanvas(width,height).getContext('2d');hand.imageSmoothingQuality='high';
 hand.drawImage(reg.cels[d],k%3*CEL,Math.floor(k/3)*CEL,CEL,CEL,-ax/z,-ay/z,CEL/z,CEL/z);
 round_mask(hand,x,y,hold.reach,'destination-in');round_mask(ctx,x,y,hold.reach,'destination-out');
 ctx.globalCompositeOperation='lighter';ctx.drawImage(hand.canvas,0,0);ctx.globalCompositeOperation='source-over';
}
module.exports={painted,load,patch,stamp};
