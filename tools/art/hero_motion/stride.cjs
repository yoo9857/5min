// Offline orthographic gait renderer. Coordinates in 400 px hero space:
// x across the hips, y forward, z up. Each direction observes the same step.
const {createCanvas}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const yaw={down:0,down_right:45,right:90,up_right:135,up:180,up_left:225,left:270,down_left:315};
const DEG=Math.PI/180, pitch=17*DEG;
const {sin,cos,sqrt,round,min,max,acos,atan2,hypot}=Math;
const clamp=(v,lo,hi)=>min(hi,max(lo,v));
const frames=8;
// Forward travel, distance above ground, boot pitch. The first three samples
// carry the foot backwards at ground speed, then the heel recovers under the hip.
const path=[[48,23,8],[0,22,0],[-42,31,-22],[-66,49,-49],
            [-72,60,-67],[-42,67,-72],[3,58,-44],[43,45,-10]];
const hipZ=[109,103,109,117];
// Mean heel/toe roll over the first two frame intervals, in local px.
const travel=51;
function joint(i,side,stance){
 const f=(i+(side>0?0:4))%frames;
 const [y,z,angle]=path[f], height=hipZ[f%4];
 const length=hypot(y,height-z);
 const femur=50, tibia=50;
 if(length>=femur+tibia)throw new Error('Knee hyperextension');
 // Choose the front pole for both knees in character space before projection.
 const flex=atan2(y,height-z)+acos((length*length+femur*femur-tibia*tibia)/(2*femur*length));
 const hip=[side*stance,0,height], knee=[side*stance,sin(flex)*femur,height-cos(flex)*femur];
 const ankle=[side*stance,y,z], shin=atan2(y-knee[1],knee[2]-z);
 return {hip,knee,ankle,flex,shin,foot:angle*DEG,side,phase:f};
}

const palettes={
 plate:['714338','865347','875944','c0977b','dfbfa4','57362f','311619'],
 holy:['c99255','a76e37','986135','e8cdac','e29b27','694125','3a211a'],
 leather:['504034','795033','784025','aa6231','ce8940','562a17','361912'],
 amber:['524235','643b24','60321f','965224','bf6d2b','502413','321915'],
 shade:['413041','63403b','4d2820','86412a','a75a2b','442018','28131b'],
 spruce:['50502b','634022','64321c','96592b','b57a39','54291a','30191c'],
 mage:['ffc58c','96501f','70381e','975129','bc702a','562613','36191c'],
 hair:['ffd491','985f36','7b4420','a25d2c','d59444','562d19','391a17'],
 bell:['d9b8aa','a98673','d9b8aa','dcbcae','d9b8aa','6d4636','3a1d17'],
 ink:['2b2541','221d34','4a2c20','5a3424','d6a446','2f1b15','22110e'],
};
const wardrobe={knight:'plate',paladin:'holy',berserker:'amber',swordsman:'leather',lancer:'leather',
 assassin:'shade',druid:'spruce',priest:'hair',mage:'mage',warlock:'leather',pyromancer:'amber',frost_witch:'leather',bellkeeper:'bell',archivist:'ink'};
function rgb(hex){return [0,2,4].map(k=>parseInt(hex.slice(k,k+2),16));}

// A small z-buffer lets the closer knee and toe occlude the other leg in
// profile. Outlines follow silhouettes and changes of surface depth.
function render(id,dir,i){
 const kind=wardrobe[id];
 if(!kind||!(dir in yaw))throw new Error(id+' '+dir);
 const armor=kind==='plate'||kind==='holy', trim=kind==='holy';
 const [cloth,pants,boot,dye,edge,sole,ink]=palettes[kind].map(rgb);
 const width=296,height=208,x0=148,y0=44,ss=2;
 const w=width*ss,h=height*ss,pixels=w*h;
 const canvas=createCanvas(width,height), ctx=canvas.getContext('2d');
 const hi=createCanvas(w,h), g=hi.getContext('2d'), buf=g.createImageData(w,h);
 const depth=new Float32Array(pixels).fill(-1000);
 const group=new Uint8Array(pixels);
 const theta=DEG*yaw[dir], cs=cos(theta), sn=sin(theta), elev=sin(pitch), up=cos(pitch);
 const sway=2.8*cos((i-1)*Math.PI/4);
 function project(x,y,z){
  x+=sway;
  const q=y*cs-x*sn;
  return [x0+x*cs+y*sn,y0+q*elev+(hipZ[i%4]-z)*up,q*up+z*elev];
 }
 function triangle(a,b,c,material,band,near,metal){
  const bx=b[0]-a[0],by=b[1]-a[1],cx=c[0]-a[0],cy=c[1]-a[1],det=bx*cy-by*cx;
  if(Math.abs(det)<1e-6)return;
  const l=max(0,Math.ceil(min(a[0],b[0],c[0]))),r=min(w-1,Math.floor(max(a[0],b[0],c[0])));
  const t=max(0,Math.ceil(min(a[1],b[1],c[1]))),bt=min(h-1,Math.floor(max(a[1],b[1],c[1])));
  for(let py=t;py<=bt;py++)for(let px=l;px<=r;px++){
   const u=((px-a[0])*cy-(py-a[1])*cx)/det;
   if(u<-.0001||u>1.0001)continue;
   const v=(bx*(py-a[1])-by*(px-a[0]))/det;
   if(v<-.0001||u+v>1.0001)continue;
   const z=(1-u-v)*a[2]+b[2]*u+c[2]*v,k=py*w+px;
   if(z<=depth[k])continue;
   depth[k]=z;group[k]=band;
   const light=(1-u-v)*a[3]+b[3]*u+c[3]*v;
   const gloss=(1-u-v)*a[4]+b[4]*u+c[4]*v;
   const ao=clamp((py/ss-y0)*.009+.59,.54,1);
   const tone=(.81+.44*max(-.7,light)+.055*(light>.36)+.045*(light>.83))*near*ao;
   const glint=(metal?153:46)*Math.pow(max(0,gloss),metal?24:10)*near;
   for(let j=0;j<3;j++)buf.data[k*4+j]=material[j]*tone+glint*(1-.08*j);
   buf.data[k*4+3]=255;
  }
 }
 // Ring profile [local height, lateral radius, lengthwise radius, forward offset].
 // The foot, calf and thigh each use their own anatomical axis.
 function loft(origin,rotation,profile,mat,tag,near,metal=false){
  const slices=28, a=cos(rotation),b=sin(rotation),rows=[];
  for(let j=0;j<profile.length;j++){
   const [z,rx,ry,offset=0]=profile[j],ring=[];
   const lo=profile[max(0,j-1)],hi=profile[min(j+1,profile.length-1)];
   for(let k=0;k<slices;k++){
    const u=cos(k*2*Math.PI/slices),v=sin(k*2*Math.PI/slices);
    const f=v*ry+offset;
    const p=project(origin[0]+rx*u,origin[1]+f*a-z*b,origin[2]+f*b+z*a);
    const nx=u/max(1,rx),ny=v/max(1,ry);
    const nz=-(nx*u*(hi[1]-lo[1])+ny*(v*(hi[2]-lo[2])+(hi[3]||0)-(lo[3]||0)))/(hi[0]-lo[0]);
    const ns=hypot(nx,ny,nz),forward=(ny*a-nz*b)/ns,vertical=(ny*b+nz*a)/ns;
    const lateral=nx/ns,xx=lateral*cs+forward*sn,q=forward*cs-lateral*sn;
    const yy=vertical*up-q*elev,zz=q*up+vertical*elev;
    ring.push([p[0]*ss,p[1]*ss,p[2],-.50*xx+.72*yy+.48*zz,-.26*xx+.46*yy+.85*zz]);
   }
   rows.push(ring);
   if(j===0)continue;
   for(let k=0;k<slices;k++){
    const n=(k+1)%slices,prev=rows[j-1];
    triangle(prev[k],prev[n],ring[n],mat,tag,near,metal);
    triangle(prev[k],ring[n],ring[k],mat,tag,near,metal);
   }
  }
 }
 const joints=[-1,1].map(side=>joint(i,side,armor?21:20));
 for(const {side,knee,ankle,flex,shin,foot} of joints){
  const tag=side<0?20:0;
  const near=clamp(.92-.11*side*sn+.0021*ankle[1]*cs,.73,1.04);
  const plain=kind==='bell', bare=kind==='mage'||kind==='hair'||plain;
  loft(knee,flex,[[-12,.1,.1],[-8,14,13],[1,17,17],[15,18,19],[34,20,23],[53,22,24],[61,.1,.1]],cloth,tag+1,near);
  if(!armor&&!bare){
   loft(knee,flex,[[-4,14,15],[1,19,20],[7,18,19],[11,17,18],[15,20,22],[21,18,20]],cloth,tag+2,near);
  }
  loft(ankle,shin,[[-4,15,16],[5,18,18],[26,17,18],[41,15,15],[50,14,14],[57,.1,.1]],bare?cloth:boot,tag+3,near);
  loft(ankle,shin,[[-5,16,16],[6,18,19],[14,17,18],[28,19,19],[33,20,20],[35,16,16]],dye,tag+4,near,armor);
  if(!plain)loft(ankle,shin,[[25,18,18],[28,21,22],[36,22,23],[39,20,21],[40,15,16]],armor&&!trim?boot:dye,tag+5,near,armor);
  if(!plain)loft(ankle,shin,[[34,21,21],[35,22.6,23.4],[38,22.3,23.3],[39,19,20]],edge,tag+6,near,armor);
  if(armor){
   const cap=(flex+shin)*.5;
   loft(knee,cap,[[-17,10,9,6],[-12,21,19,5],[0,23,24,5],[13,20,17,4],[19,5,9,4],[20,.1,.1,4]],trim?edge:boot,tag+7,near,true);
   loft(knee,cap,[[-15,7,8,9],[-10,20,15,11],[1,23,18,15],[12,17,15,12],[18,7,8,10],[20,.1,.1,7]],dye,tag+8,near,true);
   loft(knee,cap,[[-11,13,8,16],[-8,22,15,13],[-5,22.5,17,14],[-3,21,13,14]],edge,tag+13,near,true);
  }
  loft(ankle,foot,[[-21,.1,.1,8],[-20,17,24,9],[-18,21,29,9],[-12,21,29,9],[-9,17,24,9]],sole,tag+9,near);
  loft(ankle,foot,[[-13,20,28,9],[-8,21,29,9],[0,20,26,7],[7,18,21,4],[11,12,12,2],[12,.1,.1]],dye,tag+10,near,armor);
  loft(ankle,foot,[[-12,17,14,21],[-7,21,18,21],[-1,20,17,20],[6,16,14,18],[9,10,9,16],[10,.1,.1,16]],armor&&!trim?edge:dye,tag+11,near,armor);
  loft(ankle,foot,[[-15,20,28,9],[-14,21.5,30,9],[-11,21.5,30,9],[-10,20,28,9]],armor?boot:pants,tag+12,near,armor);
  for(const off of [-6,4,14,24]){
   const radius=off===24||off===-6?13:16;
   loft(ankle,foot,[[-22,radius,1,off],[-21,radius,2.1,off],[-19,radius,3,off]],pants,tag+14,near*.79);
  }
 }
 // Brown ink instead of black: a strong outer line and fine seams at occlusions.
 const ring=(radius)=>Array.from({length:12},(_,k)=>round(sin(k*Math.PI/6)*radius)*w+round(cos(k*Math.PI/6)*radius));
 const thick=ring(3.4*ss),thin=ring(1.75*ss);
 const out=g.createImageData(w,h);
 for(let k=0;k<pixels;k++){
  if(group[k]===0){
   if(thick.some(d=>group[k+d]))out.data.set([...ink,255],k*4);
   continue;
  }
  let line=0;
  for(const d of thin){
   if(depth[k]-depth[k+d]>14) {line=.87;break;}
   if(group[k]!==group[k+d]&&depth[k]>=depth[k+d])line=.54;
  }
  for(let c=0;c<3;c++)out.data[k*4+c]=(1-line)*buf.data[k*4+c]+line*ink[c];
  out.data[k*4+3]=255;
 }
 g.putImageData(out,0,0);
 ctx.imageSmoothingQuality='high';ctx.drawImage(hi,0,0,width,height);
 // Fixed space for the projected toe at ground contact, also on a diagonal.
 const clearance=3+elev*(Math.abs(sn)*24+(cs>0?72:56)*Math.abs(cs));
 return {canvas, x:x0, y:y0+hipZ[i%4]*up, hipY:y0, sway:sway*cs, clearance, joints, project};
}
module.exports={render,yaw,joint,frames,travel};
