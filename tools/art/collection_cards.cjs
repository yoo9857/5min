// Small runtime textures for the gallery grid. Full sources are loaded only by the art viewer.
// node tools/art/collection_cards.cjs
const fs = require("node:fs");
const path = require("node:path");
const {createCanvas,loadImage}=require("../../art/build/motion/node_modules/@napi-rs/canvas");
const root=path.resolve(__dirname,"../../art/collection");
const folder=path.join(root,"cards");
fs.mkdirSync(folder,{recursive:true});
async function main(){
  for (const {id} of JSON.parse(fs.readFileSync(path.join(root,"prompts.json"),"utf8")).illustrations) {
    const file=path.join(root,id+".png");
    if(!fs.existsSync(file))continue;
    const img=await loadImage(file);
    const c=createCanvas(408,Math.round(408*img.height/img.width));
    const ctx=c.getContext("2d");
    ctx.imageSmoothingQuality="high";
    ctx.drawImage(img,0,0,c.width,c.height);
    fs.writeFileSync(path.join(folder,id+".jpg"),c.toBuffer("image/jpeg",95));
    console.log(id,img.width,img.height,c.width,c.height);
  }
}
main().catch(e=>{console.error(e); process.exitCode=1;});
