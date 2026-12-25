// Input registrations are in a 200-unit square, with crown y=0, sole y=200.
// Work on connected characters, not rigid grid cuts: a flowing cloak can cross a cell.
const {createCanvas,loadImage}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const fs=require('fs');
const root='art/sprites/raw/hero_motion/';
const rows=['down','up','left','right','down_right','down_left','up_left','up_right'];
const clamp=(n,a,b)=>Math.max(a,Math.min(b,n));
const round=n=>Math.round(n*100)/100;

// Clear the green screen in place.
function unscreen(rgba,w,h,greenFabric){
 const count=w*h,screen=new Uint8Array(count);
 for(let i=0;i<count;i++){
  const j=i*4,r=rgba[j],g=rgba[j+1],b=rgba[j+2];
  if((g>=205&&g-Math.max(r,b)>175)||(g>=105&&Math.max(r,b)<.26*g))screen[i]=1;
 }
 for(let i=0;i<count;i++){
  const j=i*4,r=rgba[j],g=rgba[j+1],b=rgba[j+2];
  // The art has dark outlines. Limit spill to the border so green fabric survives.
  const spill=g-Math.max(r,b);
  if(screen[i]){rgba[j+3]=0;continue;}
  if(spill<15||g<28)continue;
  // Deep folds and interior gaps can trap a few bright key pixels.
  if(greenFabric&&spill<=86&&![-1,1,w,-w,w+1,w-1,1-w,-w-1,2,-2,2*w,-2*w].some(d=>screen[i+d]))continue;
  const a=clamp((247-spill)/214,0,1);
  if(a<.055){rgba[j+3]=0;continue;}
  rgba[j+1]=clamp((g-255*(1-a))/a,0,Math.max(r,b)/a+8);
  rgba[j]=r/a;rgba[j+2]=b/a;rgba[j+3]=255*a;
 }
}

// A whole sheet without its green screen, everything in its place. despill also clears green trapped between hair strands.
function cutout(im,{despill=false}={}){
 const {width:w,height:h}=im,ctx=createCanvas(w,h).getContext('2d');ctx.drawImage(im,0,0);
 const data=ctx.getImageData(0,0,w,h),p=data.data;
 unscreen(p,w,h,false);
 if(despill)degreen(p);
 ctx.putImageData(data,0,0);
 return ctx.canvas;
}

// For costumes without any green: no pixel may stay greener than its other colours.
function degreen(p){
 for(let i=0;i<p.length;i+=4){
  const spill=p[i+1]-Math.max(p[i],p[i+2]);
  // A clear green trapped between hair strands becomes the brown of the ink around it.
  if(spill>14){const g=p[i+1];p[i]=g*.62;p[i+1]=g*.4;p[i+2]=g*.24;}
  else if(spill>0)p[i+1]-=spill;
 }
}

function clean(img){
 const c=createCanvas(img.width,img.height).getContext('2d');c.drawImage(img,0,0);
 const data=c.getImageData(0,0,img.width,img.height);degreen(data.data);c.putImageData(data,0,0);
 return c.canvas;
}

function extract(im,keyed=true,greenFabric=false){
 const {width:w,height:h}=im;
 const ctx=createCanvas(w,h).getContext('2d');ctx.drawImage(im,0,0);
 const rgba=ctx.getImageData(0,0,w,h).data;
 const tags=new Int32Array(w*h);
 if(keyed)unscreen(rgba,w,h,greenFabric);
 const queue=new Int32Array(tags.length);
 const parts=[];
 let count=0;
 for(let i=0;i<tags.length;i++){
  if(tags[i]||rgba[4*i+3]<32)continue;
  const tag=++count;
  let x1=w,x2=0,y1=h,y2=0,n=1;queue[0]=i;tags[i]=tag;
  for(let p=0;p<n;p++){
   const k=queue[p],x=k%w,y=(k-x)/w;
   x1=Math.min(x1,x);x2=Math.max(x2,x);y1=Math.min(y1,y);y2=Math.max(y2,y);
   for(const step of [-1,1,w,-w]){
    const q=k+step;
    if(q>=0&&q<tags.length&&!tags[q]&&rgba[q*4+3]>=32){queue[n++]=q;tags[q]=tag;}
   }
  }
  if(n<w*h/1500)continue;
  if(!x1||!y1||x2>=w-1||y2>=h-1)throw Error('Cropped sprite '+[x1,y1,x2,y2]);
  const img=createCanvas(x2-x1+1,y2-y1+1);
  const dst=img.getContext('2d'),data=dst.createImageData(img.width,img.height);
  for(let y=y1;y<=y2;y++)for(let x=x1;x<=x2;x++){
   const q=y*w+x;
   if(tags[q]===tag)data.data.set(rgba.subarray(q*4,q*4+4),((y-y1)*img.width+x-x1)*4);
  }
  dst.putImageData(data,0,0);
  parts.push({img,x:(x1+x2)/2,y:(y1+y2)/2,top:y1});
 }
 return parts.sort((a,b)=>a.y-b.y);
}

async function read(id){
 const poses={};
 for(const [j,file] of ['axes','diagonals'].entries()){
  const path=root+id+'/'+file+'.png';
  const parts=extract(await loadImage(path),true,id==='druid'||id==='lancer');
  if(parts.length!==28)throw Error(path+' expected 28 poses, got '+parts.length+' '+parts.map(p=>[p.x,p.y].join(',')).join(' '));
  for(let r=0;r<4;r++){
   poses[rows[j*4+r]]=parts.slice(7*r,7*r+7).sort((a,b)=>a.x-b.x).map(({img})=>img);
  }
 }
 return poses;
}

function guide(id,poses){
 const step=220, out=createCanvas(step*poses.down.length,step*8),c=out.getContext('2d');
 c.fillStyle='#263448';c.fillRect(0,0,out.width,out.height);
 const font='10px Arial';
 for(const [r,dir] of rows.entries()){
  for(let k=0;k<poses[dir].length;k++){
   const img=poses[dir][k],scale=200/img.height;
   c.save();c.translate(k*step+10,r*step+10);
   c.drawImage(img,100-img.width*scale/2,0,img.width*scale,200);
   c.font=font;c.fillStyle='#a1ceee';c.fillText(dir+' '+k,0,9);
   for(let a=20;a<=180;a+=20){
    c.fillStyle=a===100?'#ffd85a96':'#87d2f34d';c.fillRect(a,35,1,151);c.fillRect(12,a,176,1);
    c.fillStyle='#a7cde5';c.fillText(String(a),a-6,210);c.fillText(String(a),-9,a+3);
   }
   c.restore();
  }
 }
 fs.writeFileSync('art/build/motion/'+id+'-grid.png',out.toBuffer('image/png'));
}
if(require.main===module)(async()=>{for(const id of process.argv.slice(2))guide(id,await read(id));})();
module.exports={read,rows,guide,round,root,extract,cutout,clean};
