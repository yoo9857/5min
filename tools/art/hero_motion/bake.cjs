// Preserve the exact illustrated portrait for the default pose. All other
// drawings are packed offline from each hero's two directional sheets.
const fs = require('node:fs');
const path = require('node:path');
const {createCanvas,loadImage} = require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {pack:directions} = require('./directions.cjs');
const drawn = require('./drawn.cjs');
const {buildBase}=require('./base.cjs');
const registrations = {...require('./melee.json'),...require('./casters.json')};
const standard = require('../../../art/sprites/portraits/standard.json');
const [width,height] = standard.canvas;
const BODY = 0, HEAD = 1, HELD = 2;

function select(labels, outline, part) {
  const edges = outline.map(([x,y],i) => [x,y,...outline[(i+1)%outline.length]]);
  for(let y=0;y<height;y++) {
    const row=y+.5, xs=[];
    for(const [x0,y0,x1,y1] of edges){
      if((y0>row)!==(y1>row)) xs.push(x0+(row-y0)*(x1-x0)/(y1-y0));
    }
    xs.sort((a,b)=>a-b);
    for(let i=0;i<xs.length;i+=2) {
      const x0=Math.max(0,Math.ceil(xs[i]-.5)), x1=Math.min(width,Math.ceil(xs[i+1]-.5));
      if(x1>x0) labels.fill(part,y*width+x0,y*width+x1);
    }
  }
}

function pack(pixels, full=false){
  let left=width,top=height,right=-1,bottom=-1;
  for(let i=0;i<pixels.length;i++) if(pixels[i]>>>24) {
    const x=i%width, y=Math.floor(i/width);
    left=Math.min(left,x); top=Math.min(top,y);
    right=Math.max(right,x); bottom=Math.max(bottom,y);
  }
  if(right<left || bottom<top) throw new Error('Empty sprite');
  left=full?0:Math.max(0,left-3);
  top=full?0:Math.max(0,top-3);
  const w=full?width:Math.min(width,right+4)-left;
  const h=full?height:Math.min(height,bottom+4)-top;
  const canvas=createCanvas(w,h), ctx=canvas.getContext('2d'), data=ctx.createImageData(w,h);
  const out=new Uint32Array(data.data.buffer);
  for(let y=0;y<h;y++) {
    const start=(top+y)*width+left;
    out.set(pixels.subarray(start,start+w),y*w);
  }
  ctx.putImageData(data,0,0);
  return {png:canvas.toBuffer('image/png'),size:[w,h],local:([x,y])=>[x-left,y-top]};
}

async function layers(id, spec){
  const portrait=await loadImage('art/sprites/portraits/'+id+'.png');
  if(portrait.width!==width || portrait.height!==height) throw new Error(id+' portrait size');
  const ctx=createCanvas(width,height).getContext('2d');
  ctx.drawImage(portrait,0,0);
  const original=new Uint32Array(ctx.getImageData(0,0,width,height).data.buffer);
  const labels=new Uint8Array(original.length);
  select(labels,spec.head,HEAD);
  for(const area of spec.weapon) select(labels,area,HELD);
  const parts=[BODY,HEAD,HELD].map(()=>new Uint32Array(original.length));
  for(let i=0;i<original.length;i++) parts[labels[i]][i]=original[i];
  // Keep original opaque pixels under the chin. The head can tilt without
  // opening a transparent seam at the collar or doubling the outside contour.
  const [body,head,held]=parts;
  for(let i=0;i<body.length;i++) if(labels[i]===BODY && body[i]>>>24===255){
    for(let k=1;k<=6;k++){
      const j=i-width*k;
      if(labels[j]!==HEAD || head[j]>>>24!==255) break;
      body[j]=original[j];
    }
  }
  // Continue the existing grip just under the fingers. The source never
  // shows the inside of the fist, so only sample adjoining handle pixels.
  const [gx,gy]=spec.grip;
  if(spec.underlap){
    // The shaft crosses the sleeve or cloak. Continue its neighboring fabric
    // only beneath opaque staff pixels and keep the entire staff in front.
    for(let y=spec.underlap[0];y<=spec.underlap[1];y++){
      let i=y*width;
      while(i<(y+1)*width){
        if(labels[i]!==HELD){i++;continue;}
        const a=i;
        while(labels[i]===HELD) i++;
        const b=i;
        if(!(body[a-1]>>>24) || !(body[b]>>>24)) continue;
        for(let j=a;j<b;j++){
          if(held[j]>>>24!==255) continue;
          const sample=body[a-1-Math.min(a-1-y*width,j-a,6)];
          body[j]=sample>>>24===255 ? sample : body[a-1];
        }
      }
    }
  } else for(let i=0;i<held.length;i++) if(labels[i]===HELD && held[i]>>>24===255){
    const x=i%width, y=Math.floor(i/width), d=Math.hypot(gx-x,gy-y);
    if(d>25 || d<1) continue;
    for(let k=1;k<=Math.min(d,8);k++){
      const j=Math.round(y+(gy-y)*k/d)*width+Math.round(x+(gx-x)*k/d);
      if(labels[j]===BODY && body[j]>>>24===255 && !held[j]) held[j]=original[i];
    }
  }
  // Behind the opaque hem, extend a strip of the same painted stick.
  // It becomes visible when the hand swings away from the robe.
  if(spec.occluded){
    const [a,b,x0,x1,u,v,radius]=spec.occluded;
    for(let y=a;y<=b;y++){
      const t=(y-a)/(b-a), x=Math.round(x0+(x1-x0)*t);
      const row=Math.round(u+(v-u)*t);
      let lo=0,hi=width-1;
      while(lo<hi&&!(held[row*width+lo]>>>24))lo++;
      while(hi>lo&&!(held[row*width+hi]>>>24))hi--;
      if(hi-lo<radius)throw Error('Missing source strip '+id);
      for(let k=-radius;k<=radius;k++){
        const dst=y*width+x+k;
        if(body[dst]>>>24!==255||held[dst]>>>24)continue;
        const sample=lo+Math.round((hi-lo)*(k+radius)/(2*radius));
        held[dst]=held[row*width+sample];
      }
    }
  }
  let visible=0;
  for(let i=0;i<original.length;i++){
    if(!(original[i]>>>24)) continue;
    const assembled=spec.underlap ? (head[i] || held[i] || body[i]) : (head[i] || body[i] || held[i]);
    if(assembled!==original[i]) throw new Error(id+' pixel mismatch '+i);
    visible++;
  }
  return {body:pack(body,true),head:pack(head),weapon:pack(held),visible};
}

async function bake(id, source_md5){
  const base='portrait_motion/'+id, output=path.join('art/sprites',base);
  const spec=registrations[id];
  const {body,head,weapon,visible}=await layers(id,spec);
  const meta={name:base,frame_w:width,frame_h:height,pad:[0,20],pivot:'bottom_center',anims:{}};
  const rig={source_md5,source:'portraits/'+id+'.png',fist:32,
    anchors:{neck:spec.neck,grip:spec.grip},
    heads:{neutral:{file:'head_neutral.png',anchor:head.local(spec.neck),size:head.size}},
    held:{portrait_weapon:'res://art/sprites/'+base+'/weapon.png',grip:weapon.local(spec.grip),
      tip:weapon.local(spec.tip),size:weapon.size,front:!!spec.underlap},frames:{}};
  rig.frames[0]={main:spec.grip,deg:0,head:{variant:'neutral',main:spec.neck,deg:0,scale:1}};
  const paintedArms=drawn.isDrawn(id);
  const page=await (paintedArms?drawn.pack:directions)(id,meta,rig,spec);
  fs.mkdirSync(output,{recursive:true});
  const bias=Math.atan2(spec.tip[0]-spec.grip[0],spec.grip[1]-spec.tip[1])*180/Math.PI;
  if(!rig.drawn_arms)rig.arm=await require('./attack.cjs').bakeLinks(id,output,bias);
  for(const [name,bytes] of Object.entries({'frame_00.png':body.png,'head_neutral.png':head.png,
      'weapon.png':weapon.png,'directions.png':page.toBuffer('image/png'),
      ...(page.fingers?{'fingers.png':page.fingers.toBuffer('image/png')}:{}),
      'rig.json':JSON.stringify(rig,null,2)+'\n',[id+'.json']:JSON.stringify(meta,null,2)+'\n'})){
    const file=path.join(output,name);
    if(!fs.existsSync(file)||!fs.readFileSync(file).equals(Buffer.from(bytes)))fs.writeFileSync(file,bytes);
  }
  console.log(id,visible,'portrait pixels verified,',meta.frame_count,'motion keys');
}

(async()=>{
  const jobs=JSON.parse(fs.readFileSync(0,'utf8'));
  for(const [id,stamp] of Object.entries(jobs)){
    if(id==='mage'||id==='swordsman')await buildBase(id,stamp);
    else await bake(id,stamp);
  }
})().catch(err=>{console.error(err);process.exitCode=1;});
