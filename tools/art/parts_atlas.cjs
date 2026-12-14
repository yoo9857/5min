// Import the original RGBA source atlases generated for the 40 modular tower parts.
// node tools/art/parts_atlas.cjs
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const {createCanvas, loadImage} = require("../../art/build/motion/node_modules/@napi-rs/canvas");
const folder = path.resolve(__dirname, "../../art/parts");
const dirs = ["s", "se", "e", "ne", "n"];
const inputs = {
  "foundations": [
    "base_bamboo",
    "base_bellows",
    "base_sundial",
    "base_capstan",
    "base_honeycomb",
    "base_amethyst",
    "base_lotus",
    "base_cogwheel",
    "base_whalebone",
    "base_root"
  ],
  "pillars": [
    "body_belfry",
    "body_lion",
    "body_coral",
    "body_moon",
    "body_elder",
    "body_scarab",
    "body_clock",
    "body_amber",
    "body_briar",
    "body_orbit"
  ],
  "sigils": [
    "rune_wing",
    "rune_hourglass",
    "rune_fork",
    "rune_snowdrop",
    "rune_paw",
    "rune_crescent",
    "rune_comet",
    "rune_moth",
    "rune_eddy",
    "rune_summit"
  ],
  "relics1": [
    "weapon_pinwheel",
    "weapon_roar",
    "weapon_conch",
    "weapon_moonstar",
    "weapon_sprout"
  ],
  "relics2": [
    "weapon_sunprism",
    "weapon_timekeeper",
    "weapon_firefly",
    "weapon_bloom",
    "weapon_stargazer"
  ]
};
const file = (name)=>path.join(folder,name);
function paint(image) {
  const canvas = createCanvas(image.width,image.height), ctx = canvas.getContext("2d");
  ctx.drawImage(image,0,0);
  return ctx.getImageData(0,0,image.width,image.height);
}
// Use connected silhouettes because projections can extend beyond a regular grid.
function regions(data) {
  const {width:w,height:h} = data, pixels = data.data;
  const labels = new Int32Array(w*h), stack = new Int32Array(w*h);
  let color=0;
  const boxes=[];
  for(let i=0;i<w*h;i++){
    if(labels[i]||pixels[4*i+3]<110)continue;
    const label=++color;
    let left=w,right=0,top=h,bottom=0,n=0,count=0;
    labels[i]=label;stack[n++]=i;
    while(n>0){
      const j=stack[--n],x=j%w,y=Math.floor(j/w);
      left=Math.min(left,x);right=Math.max(right,x);
      top=Math.min(top,y);bottom=Math.max(bottom,y);count++;
      for(const k of [j+1,j-1,j+w,j-w]){
        if(k>=0&&k<w*h&&Math.abs(k%w-x)<2&&!labels[k]&&pixels[4*k+3]>=110){
          labels[k]=label;stack[n++]=k;
        }
      }
    }
    if(count>800)boxes.push({left,right,top,bottom,count,label,x:(left+right)/2,y:(top+bottom)/2});
  }
  return {boxes};
}
function frame(sheet, box, scale) {
  const x = Math.max(0,box.left-2), y = Math.max(0,box.top-2);
  const width = Math.min(sheet.width,box.right+3)-x;
  const height = Math.min(sheet.height,box.bottom+3)-y;
  const w = Math.round(width*scale), h = Math.round(height*scale);
  const c = createCanvas(w,h), ctx = c.getContext("2d");
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(sheet,x,y,width,height,0,0,w,h);
  return c;
}

function bandCenter(c, start, end) {
  const {width:w,height:h} = c;
  const pixels = c.getContext("2d").getImageData(0,0,w,h).data;
  const centers = [];
  for(let y=Math.round(start*h);y<end*h;y++){
    let l=w,r=0;
    for(let x=0;x<w;x++) if (pixels[(y*w+x)*4+3]>128){
      l=Math.min(l,x);
      r=Math.max(r,x);
    }
    if(r>l)centers.push((l+r+1)/2);
  }
  assert(centers.length);
  return centers.sort((a,b)=>a-b)[centers.length>>1];
}

// The game draws the front parapet above whichever swivel the player equips.
function foreground(c, cx, cy, rx) {
  const {width:w,height:h} = c;
  const out = createCanvas(w,h), ctx = out.getContext("2d");
  const px = c.getContext("2d").getImageData(0,0,w,h);
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    if(y<cy||((x-cx)/rx)**2+((y-cy)/(rx*0.38))**2<=1)px.data[(y*w+x)*4+3]=0;
  }
  ctx.putImageData(px,0,0);
  return out;
}

function save(c,name){
  const dest=name+".png";
  fs.writeFileSync(file(dest),c.toBuffer("image/png"));
  return dest;
}
async function importSheet(name, ids, meta) {
  const im = await loadImage(file("raw/"+name+".png"));
  const {boxes}=regions(paint(im));
  const slot=ids[0].split("_")[0], spinning=slot==="weapon";
  const count = spinning ? 25 : 10;
  assert.equal(boxes.length,count,name);
  boxes.sort((a,b)=>a.y-b.y);
  const cells=[];
  for(let i=0;i<count;i+=5)cells.push(...boxes.slice(i,i+5).sort((a,b)=>a.x-b.x));
  for(let i=0;i<ids.length;i++){
    const id=ids[i];
    if(spinning){
      const row=cells.slice(i*5,i*5+5);
      const scale=250/(row[0].right-row[0].left+5);
      const views=row.map(box=>frame(im,box,scale));
      const sizes=views.map(c=>[c.width,c.height]);
      const files=views.map((c,j)=>save(c,id+"_"+dirs[j]));
      meta[id]={slot,files,dirs,size:sizes[0],sizes,mount_x:views.map(c=>bandCenter(c,0.88,0.96)),sit:0};
      continue;
    }
    const box=cells[i], w=box.right-box.left+5, h=box.bottom-box.top+5;
    const scale=slot==="rune"?104/Math.max(w,h):slot==="base"?423/w:460/h;
    const c=frame(im,box,scale);
    const cx=bandCenter(c,0.42,0.90);
    const entry={slot,files:[save(c,id)],size:[c.width,c.height],sit:0,center_x:cx};
    if(slot==="base")entry.top=Math.round(c.height*0.72);
    if(slot==="body"){
      const cy=Math.round(c.height*0.158);
      entry.sit=Math.round(c.height*0.108);
      entry.rune=Math.round(c.height*0.30);
      entry.front=save(foreground(c,cx,cy,117),id+"_front");
      entry.top=c.height-cy-62;
    }
    meta[id]=entry;
  }
}
async function main(){
  const meta={};
  for(const [name,ids] of Object.entries(inputs))await importSheet(name,ids,meta);
  assert.equal(Object.keys(meta).length,40);
  const expansion=JSON.stringify(meta,null,"\t")+"\n";
  fs.writeFileSync(file("raw/expansion.json"),expansion);
  const current=fs.readFileSync(file("parts.json"),"utf8").trimEnd();
  const original=JSON.parse(current);
  const first=current.indexOf('\n\t"base_bamboo":');
  const prefix=first===-1?current.slice(0,current.lastIndexOf("\n}")):current.slice(0,first-1);
  const combined=prefix+","+expansion.slice(1);
  assert.deepEqual(JSON.parse(combined),{...original,...meta});
  fs.writeFileSync(file("parts.json"),combined);
  console.log("Imported 40 parts with 50 views and 10 front overlays");
}
main().catch(e=>{console.error(e);process.exitCode=1;});
