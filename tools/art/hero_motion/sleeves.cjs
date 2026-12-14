// The hand and cuff are cut from one registered contact, relative to its grip.
// Both links point along +x so they can rotate independently around the elbow.
// Each row gives the original pitch, arm reach, forearm reach, visible upper
// sleeve [x,y,w,h], sleeve radius and the outline along the inner cuff edge.
const {createCanvas,loadImage,Path2D}=require('../../../art/build/motion/node_modules/@napi-rs/canvas');
const {read,root}=require('./sheets.cjs');
const fs=require('fs');

const cuts={
 knight:     [  5,112,61,[-108,-19,33,36],20,'M-58 -18 Q-73 -13 -73 1 Q-70 16 -58 18 L-57 20'],
 assassin:   [-10, 86,42,[ -59,-17,20,33],18,'M-38 -23 Q-54 -3 -40 23'],
 priest:     [-17, 91,45,[ -57,-13,9,33],19,'M-38 -21 Q-54 -6 -56 11 Q-56 24 -43 29'],
 warlock:    [-15, 90,44,[ -53,-12,14,33],19,'M-37 -21 Q-54 -6 -56 10 Q-56 24 -43 29'],
 frost_witch:[-16, 92,46,[ -68,-16,16,35],19,'M-40 -21 Q-58 -5 -59 10 Q-59 23 -45 29'],
 pyromancer: [-14, 91,45,[ -52,-12,11,30],19,'M-38 -19 Q-54 -5 -56 9 Q-56 23 -43 29'],
 druid:      [-11, 87,43,[ -54,-13,14,32],18,'M-37 -18 Q-54 -4 -54 9 Q-54 22 -42 27'],
 lancer:     [-10, 89,44,[ -58,-16,20,33],18,'M-36 -21 Q-60 2 -38 22'],
 paladin:    [ -7, 94,50,[ -70,-15,15,34],19,'M-49 -22 Q-64 -11 -62 6 Q-60 20 -46 25'],
 berserker:  [ -9, 91,45,[ -56,-16,16,31],18,'M-36 -20 Q-59 0 -38 20'],
 mage:       [-16,113,58,[ -74,-12,10,34],22,'M-50 -25 Q-69 -12 -73 9 Q-74 24 -58 36'],
 swordsman:  [ -3,121,61,[-104,-19,46,40],22,'M-58 -25 Q-74 0 -59 25'],
};

async function source(id,sheets){
 if(id==='mage'||id==='swordsman'){
  // The right-hand swordsman cel is clipped through the knuckles.
  // Use the complete opposite profile in the same hand space.
  const dir='art/sprites/'+id+'_body/',mirror=id==='swordsman';
  const meta=JSON.parse(fs.readFileSync(dir+id+'_body.json'));
  const attack=meta.anims[mirror?'attack_left':'attack_right'];
  const n=attack.frames[attack.hit],rig=JSON.parse(fs.readFileSync(dir+'rig.json'));
  return {img:await loadImage(dir+'frame_'+n+'.png'),grip:rig.frames[n].main,scale:1,mirror};
 }
 const img=(sheets||await read(id)).right[6];
 const spec=JSON.parse(fs.readFileSync(root+id+'/registration.json'));
 const [x,y]=spec.right[6];
 return {img,grip:[img.width/2+(x-100)*img.height/200,y*img.height/200],scale:(spec.height-16)/img.height};
}

async function parts(id,sheets){
 const {img,grip,scale,mirror}=await source(id,sheets);
 const [pitch,length,forearm,[x,y,w,h],r,edge]=cuts[id];
 const flat=createCanvas(200,100),f=flat.getContext('2d');
 f.translate(150,50);f.rotate(-pitch*Math.PI/180);f.scale(mirror?-scale:scale,scale);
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
 if(id==='knight'){
  s.save();s.translate(length,0);
  const plate=new Path2D('M-142 14 C-140 -11 -129 -30 -105 -30 Q-91 -30 -72 -19 Q-100 -25 -118 5 Q-144 21 -142 14 Z');
  s.save();s.clip(plate);s.drawImage(flat,-150,-50);s.restore();
  s.stroke(plate);s.restore();
 }
 // The glove includes the elbow cap. Its round overlap keeps the seam closed
 // even with the forearm curled toward the shoulder.
 const glove=createCanvas(forearm+62,98),g=glove.getContext('2d');
 g.translate(forearm+23,42);
 const cap=new Path2D(edge);
 const join=id==='knight'?' L35 27 L35 -31 L-33 -23 L-40 -18':' L35 50 L35 -35 L-28 -35';
 g.save();g.clip(new Path2D(edge+join+' Z'));
 g.drawImage(flat,-150,-50);g.restore();
 g.globalCompositeOperation='source-atop';
 if(!['assassin','swordsman','berserker','lancer'].includes(id)){
  g.strokeStyle='#2d1515a8';g.lineWidth=4;g.stroke(cap);
 }
 return {
  sleeve:{canvas:sleeve,start:[pad,pad],end:[pad+arm,pad]},
  glove:{canvas:glove,start:[23,42],end:[forearm+23,42]},
 };
}
function lengths(id){
 const [,reach,forearm]=cuts[id];
 return [reach-forearm,forearm];
}
module.exports={parts,lengths};
