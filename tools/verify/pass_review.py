"""Rebuild the offline review. Store optional earlier battle captures in chapter2/before."""
import json
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "evidence/chapter2"
GUIDE = [
    "북쪽과 서쪽 무리가 바위 사이에서 만나고, 남동쪽 굽이로 나머지 세 관문의 적이 올라옵니다.",
    "북쪽과 서쪽 길이 만나 절벽 양옆으로 갈라집니다. 두 길이 다시 만나는 돌담 아래에서는 남서쪽 길도 함께 지킬 수 있습니다.",
    "호수 때문에 남쪽 길이 동쪽으로 크게 휩니다. 대피소 서쪽 길과 호수 오른편을 함께 지켜야 합니다.",
    "북쪽 길이 별등 뒤에서 두 갈래로 나뉩니다. 양쪽 길은 수호석 앞에 닿을 때까지 따로 이어집니다.",
    "북쪽·동쪽·서쪽 무리가 하나의 얼음다리로 합쳐집니다. 남서쪽 무리와 골렘은 다리를 건너지 않습니다.",
    "북서쪽에서는 절벽 바깥 잔도와 골짜기 안쪽 잔도가 수호석 앞에서 만납니다. 동쪽으로 휘어지는 길은 남쪽 빙굴과 이어집니다.",
    "남쪽 다리를 건넌 적이 장터 양쪽 골목으로 흩어집니다. 동서로 긴 길에 두 합류점이 생깁니다.",
    "서쪽에서 오는 길과 남서쪽에서 오는 길이 서로 다른 다리를 건넙니다. 동쪽 두 길까지 네 방향을 봐야 합니다.",
    "북쪽 무리가 얼어붙은 호수 양쪽으로 나뉩니다. 골렘이 오는 남쪽 길은 호수를 지나지 않습니다.",
    "북쪽 산등성이와 남쪽 쌍다리에서 각각 길이 갈라집니다. 남쪽에서 출발하는 서리 골렘이 어느 다리를 건너는지 확인하세요.",
]


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def route_sheet(rows):
    """One scale for all ten stages. Each path is sampled from MapLayout.route."""
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="1500" height="1050" viewBox="0 0 1500 1050">',
             '<rect width="1500" height="1050" fill="#09182b"/>',
             '<g font-family="Malgun Gothic, sans-serif" fill="#ecf6ff">',
             '<text x="37" y="42" font-size="15" fill="#8dcbeb" letter-spacing="4">CHAPTER 02</text>',
             '<text x="35" y="86" font-size="34" font-weight="bold">얼어붙은 고개</text>',
             '<text x="1465" y="81" font-size="18" text-anchor="end" fill="#afc6da">● 관문 　◆ 수호석　'
             '<tspan fill="#ffbc73">━ 남쪽 길　</tspan><tspan fill="#83e0ff">━ 그 외 행군로　</tspan>'
             '<tspan fill="#439ec9">━ 물길</tspan></text>']

    def line(points, color, width):
        coords = " ".join(f"{x},{y}" for x, y in points)
        parts.append(f'<polyline points="{coords}" fill="none" stroke="{color}" stroke-width="{width}"/>')

    def dot(x, y, radius, color):
        parts.append(f'<circle cx="{x}" cy="{y}" r="{radius}" fill="{color}"/>')

    for i, row in enumerate(rows):
        x, y = 32 + (i % 5) * 289, 115 + (i // 5) * 459
        ends = {tuple(path[-2]) for group in row["paths"].values() for path in group}
        parts += [f'<g transform="translate({x} {y})">',
                  '<rect width="279" height="444" rx="18" fill="#102841" stroke="#254866"/>',
                  f'<text x="17" y="35" font-size="20" font-weight="bold"><tspan fill="#8bd7fc">2-{i+1}　</tspan>{escape(row["name"])}</text>',
                  f'<text x="17" y="64" font-size="15" fill="#9fbcd2">최종 진입로 {len(ends)}개　다리 {row["b"]}개</text>',
                  '<g transform="translate(139.5 255) scale(2.35)" stroke-linecap="round" stroke-linejoin="round">']
        for a, b, r, *_ in row["hills"]:
            if abs(a) + r < 58 and abs(b) + r < 72:
                dot(a, b, r, "#213e58")
        for a, b, c, d, radius, _ in row["ridges"]:
            line([[a,b],[c,d]], "#587a96", radius * 2)
            line([[a,b],[c,d]], "#a3bdcc", radius * 0.81)
        for a, b, r, *_ in row["ponds"]:
            dot(a, b, r, "#2278a3")
        if row["water"]:
            line([[max(-54,min(54,a)),b] for a,b in row["water"]["path"]], "#2278a3", row["water"]["width"])
        for key in sorted(row["paths"],key=lambda k:k=="south"):
            for path in row["paths"][key]:
                line(path,"#061929",3.35)
                line(path,"#ffbc73" if key=="south" else "#83e0ff",1.53)
        for key, group in row["paths"].items():
            a,b = group[0][0]
            dot(a,b,3.2,"#061929")
            dot(a,b,2.15,"#ffbc73" if key=="south" else "#d9f5ff")
        parts.append('<path d="M0 -4.7 L4 0 L0 4.7 L-4 0Z" fill="#fff1a8" stroke="#483421" stroke-width="1.1"/></g></g>')
    parts.append('</g></svg>')
    return "\n".join(parts)


def export():
    battle = read(OUT / "battle/summary.json")
    lobby = read(OUT / "lobby/summary.json")
    march = read(ROOT / "evidence/boss_march/march.json")
    if battle["problems"] or battle["errors_logged"] or lobby["issues"] or lobby["errors"] or march["problems"]:
        raise ValueError("Resolve verification issues before publishing the review")
    shots = battle["shots"]
    assert all((OUT / "battle" / (s + ".png")).is_file() for s in shots)
    captures = {
        "earlier": [s for s in shots if (OUT / "before" / (s + ".png")).is_file()],
        "sheets": [s for s in shots if s.startswith("compare_")],
    }
    stages = read(ROOT / "data/generated/stages.json")
    rows = []
    for n, record in enumerate(battle["stages"], 1):
        key = f"pass_{n}"
        assert record["stage"] == key
        terrain = read(ROOT / f"data/config/maps/{key}.json")["terrain"]
        paths = record["routes"]
        assert len(paths) == 5 and all(path[-1] == [0, 0] for group in paths.values() for path in group)
        prefix = f"{n:02}_{key}_"
        scenes = [s for s in shots if s.startswith(prefix)]
        assert prefix + "hud" in scenes
        rows.append(dict(name=record["name"], copy=GUIDE[n-1], scene=scenes, paths=paths, b=record["bridges"],
                         water=terrain.get("river"), ponds=terrain["ponds"], hills=terrain["hills"],
                         ridges=terrain["winter"]["ridges"], sites=terrain["winter"]["sites"],
                         first=march["first_attacks"][key], story=stages[key]["synopsis"]))
    assert len(rows) == 10
    (OUT / "routes.svg").write_text(route_sheet(rows), encoding="utf-8")
    page = PAGE.replace("__DATA__", json.dumps(rows, ensure_ascii=False, separators=(",", ":")))
    (OUT / "review.html").write_text(page.replace("__CAPTURES__", json.dumps(captures)), encoding="utf-8")


PAGE = """<!doctype html>
<html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>얼어붙은 고개 · 전장과 행군로</title>
<style>
*{box-sizing:border-box}body{background:radial-gradient(ellipse at top,#183351,#0b1426 75%);margin:0;color:#eef6ff;font:15px/1.56 'Malgun Gothic',sans-serif;word-break:keep-all;min-height:100dvh}main{max-width:1280px;padding:22px 28px;margin:auto}
header,.buttons,nav,footer{display:flex;gap:8px;flex-wrap:wrap;align-items:center}header,footer{justify-content:space-between}
h1{font-size:clamp(21px,2.5vw,31px);letter-spacing:-.06em;margin:0}h1 small{font-size:15px;color:#93d6fc;margin-right:16px;letter-spacing:.06em}
a{color:#bee4ff;text-decoration:none;border-bottom:1px solid #50809e}nav{margin:15px 0 22px;gap:6px}
button{font:inherit;cursor:pointer;border:1px solid #406589;background:#132a44;border-radius:8px;color:#dfedff;min-height:39px;padding:6px 12px}
button[aria-pressed=true]{color:#1f2331;background:#ffd48c;border-color:#fbe5ac;font-weight:bold}
button:enabled:hover,button:focus-visible,#art:focus-visible{outline:2px solid #8fccf4}
button:disabled{opacity:.46;cursor:default}nav button{flex:1;font-weight:bold;min-width:65px;font-size:17px}
#grid{display:grid;grid-template-columns:1fr 1.08fr 0.99fr;align-items:start;gap:28px}section{min-width:0}
h2{color:#ffdc98;font-size:clamp(20px,2vw,25px);margin:0 0 14px;letter-spacing:-.05em}p{margin:0 0 20px}
.versions{display:flex;gap:4px;align-items:center}.versions button{min-width:58px;min-height:36px}
.versions small{color:#afceed;margin-left:5px}.versions button[aria-pressed=true]{background:#bdeeff;border-color:#c5efff}
#art{width:100%;height:auto;max-height:max(410px,calc(100vh - 270px));object-fit:contain;cursor:zoom-in;border-radius:12px;display:block;margin-top:9px}
#modes,#sheets{gap:4px;margin-top:10px;justify-content:center}#modes button,#sheets button{padding:5px 8px;flex:auto}
#board{background:linear-gradient(162deg,#264965,#132639);border-radius:16px;border:1px solid #3c6887;text-align:center}
svg{width:100%;max-height:max(345px,calc(100vh - 304px));display:block}#gates{margin-top:12px;justify-content:center}
button{font-size:13px}.buttons button{padding:6px 10px}aside{padding-top:8px}aside div{border-top:1px solid #324965;padding:18px 0 10px;color:#b8d1eb}
aside b{color:#f0f8ff}aside small,footer{font-size:13px;color:#9fb9d2}#copy{font-size:17px}#tale{color:#bcd1ed;font-size:15px}
footer{margin-top:18px;padding:14px 0;border-top:1px solid #304967}
dialog{background:#0b1426;color:#eef6ff;border:1px solid #456487;border-radius:14px;padding:0;max-width:96vw;max-height:96dvh}
dialog::backdrop{background:#030817ed}dialog img{display:block;max-width:100%;margin:auto;cursor:zoom-out}
.bar{position:sticky;top:0;background:#101f36f7;padding:10px 12px;border-bottom:1px solid #385271}
.bar header{gap:8px}.bar strong{margin-right:auto;color:#ffdc98}.bar button{min-height:36px}
#sheets:empty{display:none}
.flow{stroke-dasharray:1.25 5;animation:walk 1.6s linear infinite}@keyframes walk{to{stroke-dashoffset:-12.5}}
@media(prefers-reduced-motion:reduce){.flow{animation:none}}
@media(max-width:980px){#grid{grid-template-columns:1fr 1fr;gap:20px}aside{grid-column:span 2}main{padding:14px}}
@media(max-width:590px){#grid{display:flex;flex-direction:column}section,aside{width:100%}nav button{min-width:17%;font-size:14px}svg{max-height:52vh}#art{max-height:66vh}.bar strong{flex-basis:100%}.bar small{font-size:12px}}
</style>
<main>
<header><h1><small>CHAPTER 02</small>얼어붙은 고개</h1><div class="buttons"><a href="lobby/ko_pass_1.png">챕터 지도</a>　<a href="routes.svg">행군로 10곳 비교</a>　<button id="gallery">전장 10곳 모아보기</button></div></header>
<nav aria-label="스테이지"></nav>
<div id="grid">
<section>
<div class="versions" aria-label="전장 캡처"><button id="previous">이전</button><button id="current">현재</button><small id="availability"></small></div>
<img id="art" alt="실제 Godot 전장" role="button" tabindex="0"><div class="buttons" id="modes" aria-label="장면"></div></section>
<section id="route"><div id="board"><svg viewBox="-57 -73 114 146" aria-label="관문별 행군 경로"></svg></div><div class="buttons" id="gates"></div></section>
<aside><h2></h2><p id="copy"></p><div id="routes"></div><div id="time"></div><div><p id="tale"></p><small>길의 점은 이동 방향을 나타냅니다. 관문마다 게임에서 경로를 32회 뽑아 겹치는 선을 합쳤습니다. 수호석은 가운데 금빛 마름모입니다.</small></div></aside>
</div>
<footer><span>← → 키로 스테이지를 넘기고 V 키로 전장 캡처를 비교하세요. 행군로는 현재 지도 기준입니다.</span><span><a href="lobby/ko_pass_10.png">정상 지도</a></span></footer></main>
<dialog aria-labelledby="zoomTitle"><div class="bar"><header>
<strong id="zoomTitle"></strong><div class="versions"><button id="zoomPrevious">이전</button><button id="zoomCurrent">현재</button><small id="zoomHint"></small></div>
<button id="close">닫기</button></header><div id="sheets" class="buttons" aria-label="전장 모아보기"></div></div>
<img alt="확대 보기"></dialog>
<script>
const data=__DATA__;
const {earlier,sheets}=__CAPTURES__;
const $=s=>document.querySelector(s), img=$('#art'), modal=$('dialog');
const gates={all:'전체',north:'북',west:'서',east:'동',southwest:'남서',south:'남'};
const names={hud:'플레이',core:'중앙',vista:'경관',landmark:'지형지물',gate:'관문',bridge:'다리'};
let stage=0,gate='all',mode='hud',previous=false,sheet=null,sheetPrevious=false;
const kind=s=>s.split('_').pop();
const scene=()=>data[stage].scene.find(s=>kind(s)===mode);
const source=(s,old)=>(old?'before/':'battle/')+s+'.png';
const sceneTitle=()=>('2-'+(stage+1)+'　'+data[stage].name+' · '+names[mode]);
function buttons(id,keys,caption,current,action){
 const cell=$(id);cell.replaceChildren();
 keys.forEach(k=>{const b=document.createElement('button');b.textContent=caption(k);b.setAttribute('aria-pressed',k===current);b.onclick=()=>action(k);cell.append(b)})
}
function versions(oldButton,newButton,hint,key,old,select){
 const available=earlier.includes(key);
 oldButton.disabled=!available;
 oldButton.setAttribute('aria-pressed',old);newButton.setAttribute('aria-pressed',!old);
 hint.textContent=available?'':'이전 캡처 없음';
 oldButton.onclick=()=>{if(available)select(true)};
 newButton.onclick=()=>select(false);
}
function showCapture(){
 const key=scene();
 if(!earlier.includes(key))previous=false;
 versions($('#previous'),$('#current'),$('#availability'),key,previous,v=>{previous=v;showCapture()});
 img.src=source(key,previous);
 img.alt=sceneTitle()+(previous?' 이전':' 현재')+' 확대';
 if(modal.open)showLarge();
}
function showLarge(){
 const key=sheet||scene();
 if(sheet&&!earlier.includes(sheet))sheetPrevious=false;
 const old=sheet?sheetPrevious:previous;
 $('#zoomTitle').textContent=sheet?'전장 10곳 · '+names[kind(sheet)]:sceneTitle();
 const large=$('dialog img');
 large.src=source(key,old);
 large.alt=$('#zoomTitle').textContent+(old?' 이전':' 현재');
 versions($('#zoomPrevious'),$('#zoomCurrent'),$('#zoomHint'),key,old,v=>{
  if(sheet){sheetPrevious=v;showLarge()}else{previous=v;showCapture()}
 });
}
function render(){
 const a=data[stage], modes=a.scene.map(kind);
 if(!modes.includes(mode))mode='hud';
 buttons('nav',data.map((v,i)=>i),i=>'2-'+(1+i),stage,i=>{stage=i;render()});
 buttons('#modes',modes,k=>names[k],mode,k=>{mode=k;render()});
 buttons('#gates',Object.keys(gates),k=>gates[k],gate,k=>{gate=k;render()});
 showCapture();
 $('h2').textContent='2-'+(stage+1)+'　'+a.name;$('#copy').textContent=a.copy;$('#tale').textContent=a.story;
 const [start,lo,hi]=a.first;
 $('#time').innerHTML='<b>서리 골렘</b><br>출발 '+start+'초　첫 타격 '+lo.toFixed(1)+'~'+hi.toFixed(1)+'초<br><small>타워와 감속이 없는 조건에서 전장별 9회 측정</small>';
 let v='';
 const line=(pts,c,w,cls='')=>'<polyline points="'+pts.map(p=>p.join(',')).join(' ')+'" fill="none" stroke="'+c+'" stroke-width="'+w+'" stroke-linejoin="round" stroke-linecap="round" class="'+cls+'"/>';
 const dot=(x,y,r,c)=>'<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+c+'"/>';
 for(const [x,y,r] of a.hills)v+=dot(x,y,r,'#6c90ac55');
 for(const [x,y,u,w,r] of a.ridges)v+=line([[x,y],[u,w]],'#85b5d4',2*r)+line([[x,y],[u,w]],'#cbeafe',0.9*r);
 for(const [x,y,r] of a.ponds)v+=dot(x,y,r,'#3cb0d2');
 if(a.water)v+=line(a.water.path,'#3cb0d2',a.water.width);
 for(const [k,x,y,s] of a.sites)v+=dot(x,y,0.86*s,['brazier','cairn','fire','festoon'].includes(k)?'#ff9b50':'#a5eaff');
 const paths=Object.entries(a.paths),sel=paths.filter(([k])=>gate==='all'||gate===k);
 for(const [,list] of paths)for(const r of list)v+=line(r,'#091725',3.6)+line(r,'#5e7f99',1.4);
 const routes=new Set();
 for(const [key,list] of sel)for(const r of list){
   v+=line(r,'#eab674',1.65)+line(r,'#fff5cd',1.52,'flow');
   routes.add(r.slice(-2,-1).toString())
 }
 for(const [key,list] of paths){
  const [x,y]=list[0][0],on=gate==='all'||gate===key;
  v+=dot(x,y,5.4,'#071e31')+dot(x,y,4.85,on?'#f1cd8a':'#7895ac')+'<text x="'+x+'" y="'+(y+1.38)+'" text-anchor="middle" font-size="4.15" font-weight="bold" fill="#081a31">'+gates[key]+'</text>';
 }
 $('svg').innerHTML=v+'<path d="M0 -5 L4 0 L0 5 L-4 0Z" stroke="#3c220d" fill="#ffd471" stroke-width="0.9"/>';
 const variants=sel.reduce((total,[,paths])=>total+paths.length,0);
 $('#routes').innerHTML='<b>'+gates[gate]+' 관문</b>　경로 '+variants+'개　전장 내 다리 '+a.b+'개<br><small>갈림길을 지나 수호석에 직접 닿는 길은 '+routes.size+'개입니다.</small>';
}
function chooseSheet(name){
 sheet=name;
 buttons('#sheets',sheets,k=>names[kind(k)],sheet,chooseSheet);
 showLarge();
}
$('#gallery').disabled=!sheets.length;
$('#gallery').onclick=()=>{
 sheetPrevious=previous;
 chooseSheet(sheets.find(s=>kind(s)===mode)||sheets.find(s=>kind(s)==='core')||sheets[0]);
 modal.showModal();modal.scrollTop=0;
};
img.onclick=()=>{sheet=null;$('#sheets').replaceChildren();showLarge();modal.showModal();modal.scrollTop=0};
img.onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();img.onclick()}};
$('#close').onclick=()=>modal.close();
modal.onclick=e=>{if(e.target===modal||e.target===$('dialog img'))modal.close()};
document.onkeydown=e=>{
 if(e.altKey||e.ctrlKey||e.metaKey)return;
 if(e.key==='v'||e.key==='V'){
  if(e.repeat)return;
  const old=modal.open&&sheet?sheetPrevious:previous;
  const target=modal.open?(old?'#zoomCurrent':'#zoomPrevious'):(old?'#current':'#previous');
  $(target).click();return;
 }
 if(!['ArrowLeft','ArrowRight'].includes(e.key))return;
 e.preventDefault();
 const delta=e.key==='ArrowLeft'?-1:1;
 if(modal.open&&sheet){chooseSheet(sheets[(sheets.indexOf(sheet)+delta+sheets.length)%sheets.length]);return}
 stage=(stage+delta+data.length)%data.length;render();
};
render()
</script></html>"""

if __name__ == "__main__":
    export()
