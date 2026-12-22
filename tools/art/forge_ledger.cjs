// 수호탑 보관함. 336 × 94 원본 여섯 벌을 2배로 굽고 행 사이에 밉맵 여백을 둔다.
const fs = require('node:fs')
const path = require('node:path')
const target = path.resolve(__dirname, '../../art/collection/trim/forge_ledger.svg')
const variants = [
  // 이름, 밝은 철, 중간 철, 깊은 철, 보석, 광택, 에나멜, 음영, 장식 단계
  ['iron','d5e2ed','758ca3','384861','a1c3cf','e3f3ed','223149','101a2a',0],
  ['steel','d2e9ff','7096c3','354779','3cbcff','c7faff','203756','101d34',1],
  ['violet','e0deff','9189bf','523e80','ad67ff','f9d8ff','302d52','151933',2],
  ['royal','ffeeb4','da9947','814337','ff7754','ffefd5','52334a','26192a',3],
  ['equipped','fff5be','e7a941','8a4933','25daff','eeffff','4a3744','281c2a',3],
  ['journal','e9e3ba','9d9a85','4e516a','6ce6de','dbfff4','203d53','0c1d33',2]
]
const def = []
const plate = []
function gradient(id,stops,dir='y'){
  const attr = dir==='x' ? 'x2="100%" y2="0%"' : dir==='d' ? 'x2="100%" y2="80%"' : 'x2="0%" y2="100%"'
  def.push('<linearGradient id="'+id+'" '+attr+'>'+stops.map(([t,c])=>'<stop offset="'+t+'%" stop-color="#'+c+'"/>').join('')+'</linearGradient>')
  return 'url(#'+id+')'
}
const black = '#070c1d'
function shape(d,fill,line='none',width=1,alpha=1) {
  return '<path d="'+d+'" fill="'+fill+'" stroke="'+line+'" stroke-width="'+width+'" opacity="'+alpha+'" stroke-linejoin="round"/>'
}
function rail(p,cut) {
  const a=p+cut, b=336-p, c=94-p
  return 'M'+a+' '+p+' H'+(b-cut)+' L'+b+' '+a+' V'+(c-cut)+' L'+(b-cut)+' '+c+' H'+a+' L'+p+' '+(c-cut)+' V'+a+' Z'
}
function emblem(x,y,scale,jewel,shine,metal){
  return '<g transform="translate('+x+' '+y+') scale('+scale+')">'+
    shape('M-6 0 L0 -7 6 0 0 7Z',metal,black,1.1)+
    shape('M-4 0 L0 -5 4 0 0 5Z',jewel,black,0.9)+
    shape('M-4 0 L0 -5 4 0 0 1Z',shine)+
    shape('M0 1 L4 0 0 5Z',black,'none',1,0.45)+'</g>'
}
for (const [row,[id,hi,mid,lo,gem,pale,field,deep,level]] of variants.entries()) {
  const m = gradient(id+'m',[[0,hi],[12,mid],[34,lo],[46,hi],[51,mid],[76,lo],[91,mid],[100,hi]])
  const rim = gradient(id+'r',[[0,lo],[6,hi],[15,mid],[26,lo],[38,hi],[47,mid],[57,lo],[80,mid],[91,hi],[100,lo]],'x')
  const facet = gradient(id+'f',[[0,hi],[26,mid],[42,hi],[56,mid],[70,lo],[95,mid]],'d')
  const surface = gradient(id+'s',[[0,field],[46,deep],[100,'0b1329']])
  const enamel = gradient(id+'e',[[0,lo],[34,mid],[50,gem],[92,lo]])
  const lit = '#'+pale, light = '#'+hi, jewel = '#'+gem
  let s = '<g transform="translate(2 '+(row*100+3)+')">'
  s += shape(rail(0.65,13),black,black,1.2)
  s += shape(rail(1.7,12.5),rim)
  s += shape(rail(3.3,11.5),m)
  s += shape(rail(5.0,10.6),black)
  s += shape(rail(6.5,10.2),surface,'#'+lo,0.95)
  s += shape('M17 8 H319 L327 16 327 43 Q214 24 9 66 V16Z',light,'none',1,0.042)
  s += shape('M18 8 H318', 'none',light,0.7,0.37)
  s += shape('M17 86 H319', 'none',light,0.75,0.25)
  // 부품 뒤의 음각 자리에 위아래 금속 날개가 물린다.
  s += shape('M6 20 L20 6 H74 L92 28 V66 L74 88 H20 L6 74Z',enamel,black,1.4)
  s += shape('M8 23 L22 8 H72 L90 29 V65 L72 86 H22 L8 71Z',surface,black,1)
  s += '<circle cx="48" cy="47" r="37" fill="#0b1326" stroke="'+facet+'" stroke-width="2"/>'
  s += '<circle cx="48" cy="47" r="33" fill="'+enamel+'" opacity=".18"/>'
  s += '<circle cx="48" cy="47" r="33.5" fill="none" stroke="'+jewel+'" stroke-width=".85" opacity=".43"/>'
  for (const flip of ['','translate(0 94) scale(1 -1)']) {
    s += '<g transform="'+(flip||'translate(0 0)')+'">'
    s += shape('M4 33 V15 L16 3 H38 L29 8 19 9 11 17 8 27Z',facet,black,1)
    s += shape('M5 19 L5 15 17 3 H31 L23 5 17 6Z',light)
    s += shape('M6 24 L10 14 18 7 26 6 14 14Z',jewel,black,0.9)
    s += shape('M7 21 L10 14 18 7 20 7 12 15Z',lit)
    s += shape('M55 5 H101 L91 9 H79 L87 20 73 12Z',facet,black,0.9)
    s += shape('M65 6 H94 L89 7 75 8 81 14Z',light,'none',1,0.81)
    s += shape('M103 5 L117 5 105 7 H98Z',light,'none',1,0.67)
    s += shape('M278 3 H321 L333 15 V36 L328 29 326 19 317 10 294 8Z',facet,black,1)
    s += shape('M281 3 H321 L331 13 318 6 297 6Z',light)
    s += shape('M296 6 L319 6 330 16 331 27 324 16 316 10Z',black)
    s += shape('M302 7 L319 7 328 16 330 23 323 14 316 9Z',jewel)
    s += shape('M302 7 L319 7 322 10 314 8Z',lit)
    if(level>0) s += shape('M315 13 L322 17 325 25 321 22Z',facet,black,0.9)
    if(level>1) s += shape('M305 12 H311 L318 19 310 16Z',jewel,black,0.8)
    if(level>2) s += shape('M260 4 L274 4 295 9 279 8Z',facet,black,0.7)
    s += '</g>'
  }
  // 등급별 잠금쇠
  s += shape('M87 34 L94 47 87 60 83 47Z',m,black,0.9)
  if(level>0) s += emblem(88,47,0.79,jewel,lit,m)
  if(level>1) s += shape('M10 35 L14 47 10 59 4 47Z',m,black,1)
  if(level>1) s += emblem(9,47,0.73,jewel,lit,m)
  if(level>2) {
    s += shape('M25 5 L38 3 48 6 58 3 71 5 59 8 48 9 37 8Z',facet,black,1)
    s += shape('M25 89 L38 91 48 88 58 91 71 89 59 86 48 85 37 86Z',facet,black,1)
    for(const y of [6,88]) s += emblem(48,y,0.72,jewel,lit,m)
  }
  s += shape('M116 2 H159 L138 3.7Z M252 90 L280 92 H239Z',light,'none',1,0.87)
  plate.push(s+'</g>')
}
const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="680" height="1200" viewBox="0 0 340 600">\n<defs>\n'+def.join('\n')+'\n</defs>\n'+plate.join('\n')+'\n</svg>\n'
fs.writeFileSync(target,svg)
