// The hand and cuff are cut from one registered contact, relative to its grip.
// Both links point along +x so they can rotate independently around the elbow.
// Each row gives the original pitch, arm reach, forearm reach, visible upper
// sleeve [x,y,w,h], sleeve radius and the outline along the inner cuff edge.
const {createCanvas,loadImage,Path2D}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {read,root}=require('./sheets.cjs');
const fs=require('fs');

const cuts={
 priest:     [-17, 91,45,[ -57,-13,9,33],19,'M-38 -21 Q-54 -6 -56 11 Q-56 24 -43 29'],
 warlock:    [-15, 90,44,[ -53,-12,14,33],19,'M-37 -21 Q-54 -6 -56 10 Q-56 24 -43 29'],
 frost_witch:[-16, 92,46,[ -68,-16,16,35],19,'M-40 -21 Q-58 -5 -59 10 Q-59 23 -45 29'],
 pyromancer: [-14, 91,45,[ -52,-12,11,30],19,'M-38 -19 Q-54 -5 -56 9 Q-56 23 -43 29'],
 druid:      [-11, 87,43,[ -54,-13,14,32],18,'M-37 -18 Q-54 -4 -54 9 Q-54 22 -42 27'],
 lancer:     [-10, 89,44,[ -58,-16,20,33],18,'M-36 -21 Q-60 2 -38 22'],
 mage:       [-16,113,58,[ -74,-12,10,34],22,'M-50 -25 Q-69 -12 -73 9 Q-74 24 -58 36'],
};

async function source(id,sheets){
 if(id==='mage'){
  const dir='art/sprites/'+id+'_body/';
  const meta=JSON.parse(fs.readFileSync(dir+id+'_body.json'));
  const attack=meta.anims.attack_right;
  const n=attack.frames[attack.hit],rig=JSON.parse(fs.readFileSync(dir+'rig.json'));
  return {img:await loadImage(dir+'frame_'+n+'.png'),grip:rig.frames[n].main,scale:1};
 }
 const img=(sheets||await read(id)).right[6];
 const spec=JSON.parse(fs.readFileSync(root+id+'/registration.json'));
 const [x,y]=spec.right[6];
 return {img,grip:[img.width/2+(x-100)*img.height/200,y*img.height/200],scale:(spec.height-16)/img.height};
}

async function parts(id,sheets){
 const {img,grip,scale}=await source(id,sheets);
 const [pitch,length,forearm,[x,y,w,h],r,edge]=cuts[id];
 const flat=createCanvas(200,100),f=flat.getContext('2d');
 f.translate(150,50);f.rotate(-pitch*Math.PI/180);f.scale(scale,scale);
 f.drawImage(img,-grip[0],-grip[1]);
 // Cover the hidden half of the upper sleeve using the same painted folds.
 const arm=length-forearm,pad=r+15;
 const sleeve=createCanvas(arm+pad*2,pad*2),s=sleeve.getContext('2d');
 s.translate(pad,pad);
 s.beginPath();
 s.moveTo(0,-r);s.bezierCurveTo(-r*1.35,-r,-r*1.35,r,0,r);
 s.bezierCurveTo(arm*.5,r*1.05,arm*.62,r*.81,arm,r*.9);
 s.arc(arm,0,r*.9,Math.PI/2,-Math.PI/2,true);
 s.bezierCurveTo(arm*.63,-r*.8,arm*.52,-r,0,-r);s.closePath();
 s.save();s.clip();
 s.drawImage(flat,150+x,50+y,w,h,-r,-r,arm+2*r,r*2);
 const shade=s.createLinearGradient(-r,0,arm+r,0);
 shade.addColorStop(0,'#2c100f94');shade.addColorStop(.32,'#2c100f00');shade.addColorStop(.66,'#2c100f00');shade.addColorStop(1,'#2c100f88');
 s.fillStyle=shade;s.fillRect(-r,-r,arm+2*r,r*2);s.restore();
 s.lineWidth=3.5;s.strokeStyle='#2b1514';s.stroke();
 // The glove includes the elbow cap. Its round overlap keeps the seam closed
 // even with the forearm curled toward the shoulder.
 const glove=createCanvas(forearm+62,98),g=glove.getContext('2d');
 g.translate(forearm+23,42);
 const cap=new Path2D(edge);
 g.save();g.clip(new Path2D(edge+' L35 50 L35 -35 L-28 -35 Z'));
 g.drawImage(flat,-150,-50);g.restore();
 g.globalCompositeOperation='source-atop';
 if(id!=='lancer'){
  g.strokeStyle='#2d1515a8';g.lineWidth=4;g.stroke(cap);
 }
 return {
  sleeve:{canvas:sleeve,start:[pad,pad],end:[pad+arm,pad]},
  glove:{canvas:glove,start:[23,42],end:[forearm+23,42]},
 };
}
module.exports={parts};
