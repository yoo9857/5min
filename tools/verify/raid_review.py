"""Build evidence/boss/raid_review.html from boss_shots captures and optional numbered PNGs.

Run py tools/verify/raid_review.py after capture. The page reads sibling folders directly
and needs neither an HTTP server nor an internet connection.
"""
import argparse
import json
from pathlib import Path
import struct


ROOT = Path(__file__).resolve().parents[2] / "evidence" / "boss"
SCENES = {
    "intro_0": "일식 앞 비행", "intro_1": "덮쳐 옴", "intro_2": "제동",
    "intro_land": "착지", "intro_roar": "포효", "entrance": "전투 시작",
    "charging": "발판 충전", "exit": "숨 들이키기", "breath": "화염 발사", "echo": "반사",
    "attack": "약점 노출", "miss": "반사 실패", "shell": "껍질 파괴", "sweep": "휩쓸기 준비",
    "sweep_fire": "휩쓸기", "double": "두 발판", "second": "두 번째 발판", "both": "두 발판 완료",
    "twin_breath": "쌍갈래 화염", "result": "전투 결과",
}


def size(png):
    with png.open("rb") as f:
        f.seek(16)
        width, height = struct.unpack(">II", f.read(8))
    return f"{width} × {height}"


def shots(folder):
    files = {name: f"{folder}/{name}.png" for name in SCENES if (ROOT / folder / f"{name}.png").is_file()}
    if files:
        return {"size": size(ROOT / next(iter(files.values()))), "files": files}
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", default="dragon_battle_final")
    parser.add_argument("--previous", help="Optional intermediate version of the arena for comparison")
    parser.add_argument("--after", nargs="+", default=["illustrated", "illustrated_short", "illustrated_tall"])
    parser.add_argument("--motion", default="illustrated_motion")
    parser.add_argument("--intro", help="Optional full intro captured with boss_shots intro at the same frame rate")
    parser.add_argument("--gems", help="Optional boss_shots gems sequence at the same frame rate")
    parser.add_argument("--fps", default=24, type=int)
    args = parser.parse_args()
    groups = [group for name in args.after if (group := shots(name))]
    if not groups or args.fps < 1:
        parser.error("Supply at least one boss_shots folder with --after and a positive --fps.")
    sequence = sorted((p for p in (ROOT / args.motion).glob("*.png") if p.stem.isdecimal()),
                      key=lambda p: int(p.stem))
    frames = [f"{args.motion}/{p.name}" for p in sequence]
    split = 66 if len(frames) == 192 else 0
    landing = 0
    if args.intro:
        intro = ROOT / args.intro
        states = json.loads((intro / "summary.json").read_text(encoding="utf-8"))["frames"]
        landing = next(i for i, row in enumerate(states) if row[1] == "impact")
        frames = [f"{args.intro}/{i:04d}.jpg" for i in range(len(states))] + frames[split:]
        split = len(states)
    gems = split
    if args.gems:
        states = json.loads((ROOT / args.gems / "summary.json").read_text(encoding="utf-8"))["frames"]
        frames[gems:gems] = [f"{args.gems}/{i:04d}.jpg" for i in range(len(states))]
        split += len(states)
    data = dict(names=SCENES, before=shots(args.before), previous=shots(args.previous) if args.previous else None,
                groups=groups, fps=args.fps, frames=frames, landing=landing, gems=gems, split=split)
    html = PAGE.replace("__DATA__", json.dumps(data, ensure_ascii=False).replace("<", r"\u003c"))
    output = ROOT / "raid_review.html"
    output.write_text(html, encoding="utf-8")
    print(output, f"({len(groups)} sizes, {len(frames)} frames)")


PAGE = """<!doctype html>
<html lang="ko">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>잿불룡 · 메아리 골짜기</title>
<style>
*{box-sizing:border-box}
:root{color-scheme:dark;--muted:#acb8c5;--gold:#ffd38a;--line:#443344;--side:clamp(296px,26vw,384px)}
body{margin:0;background:radial-gradient(ellipse at 20% 0%,#3b2432,transparent 56%),#110d18;
  color:#f7f6ee;font:14px/1.5 "Segoe UI","Malgun Gothic",sans-serif;min-height:100dvh}
[hidden]{display:none!important}
button,select{font:inherit;font-weight:600;color:inherit;cursor:pointer;background:#2f2331;border:1px solid var(--line);
  border-radius:9px;padding:8px 13px;white-space:nowrap}
button:hover,select:hover{background:#483044}
button[aria-pressed=true],#play{color:#291b13;background:var(--gold);border-color:var(--gold)}
button:focus-visible,select:focus-visible,a:focus-visible{outline:3px solid #5df3e2;outline-offset:2px}
main{max-width:min(1430px,calc(123dvh + var(--side)));margin:auto;padding:0 24px}
header,nav,.row,.pair,section{display:flex;align-items:center;gap:10px}
header,.row{justify-content:space-between}
header{height:92px;border-bottom:1px solid var(--line);margin-bottom:20px}
.title{display:flex;gap:14px;align-items:center}
.portrait{width:64px;aspect-ratio:1;border-radius:50%;box-shadow:0 0 0 2px #cc9152,0 6px 12px #020712;
  background:#612336 url("../../art/raid/seal.png") 0 0 / 500% 100% no-repeat}
h1,h2,p,figure{margin:0}
h1{font-size:25px;line-height:1.25;letter-spacing:-1px}
h2{font-size:18px;letter-spacing:-.6px}
small{font-size:12px;letter-spacing:.8px;color:var(--gold);font-weight:700}
section{gap:24px;align-items:stretch;height:clamp(524px,calc(100dvh - 136px),1300px)}
.pair{flex:1;min-width:0;align-items:stretch;justify-content:center;gap:16px}
figure{display:flex;flex:1;flex-direction:column;align-items:center;min-width:0;gap:10px}
figcaption{font-size:13px;color:var(--muted);font-variant-numeric:tabular-nums}
figcaption b{margin-right:9px;color:white}
figure:last-child b{color:var(--gold)}
figure a{display:flex;align-items:flex-start;justify-content:center;min-height:0;flex:1;width:100%;cursor:zoom-in}
figure img{display:block;max-width:100%;max-height:100%;border-radius:9px;box-shadow:0 10px 30px #03060b88}
aside{display:flex;flex-direction:column;width:var(--side);gap:16px;padding:16px;border-radius:16px;
  background:#1c1621;border:1px solid var(--line);font-variant-numeric:tabular-nums}
.grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));grid-auto-rows:max-content;gap:8px;overflow-y:auto;padding:3px;
  scrollbar-color:var(--line) transparent;scrollbar-width:thin}
.grid button{padding:2px 2px 4px;overflow:hidden;display:grid;gap:3px;justify-items:center;font-size:12px}
.grid img{width:100%;min-width:0;height:clamp(40px,calc(14dvh - 87px),104px);object-fit:cover;
  object-position:50% 29%;border-radius:6px}
.grid img[src*="/intro_"],.grid img[src$="/result.png"]{object-position:50% 45%}
.nav button{font-size:18px;line-height:1;padding:7px 10px}
.note{color:var(--muted);font-size:12px;line-height:1.7;margin-top:auto;word-break:keep-all}
#motion{justify-content:center}
#motion figure{flex:0 1 55dvh}
#motion aside{align-self:center;max-height:100%}
#scrub{width:100%;accent-color:var(--gold);cursor:ew-resize;margin:0}
#play{flex:1}
#chapters{gap:5px}
#chapters button{flex:1;font-size:13px;padding:6px 4px}
#position{color:var(--gold)}
#marks img{height:clamp(42px,10dvh,110px)}
@media(max-width:900px){
 main{padding:0 14px}
 header{height:76px;margin-bottom:12px}
 section{height:auto;flex-direction:column;gap:16px}
 .pair{flex:auto;height:min(71dvh,85vw);gap:9px}
 aside{width:100%;padding:10px;gap:10px}
 .grid{display:flex;overflow-x:auto;overflow-y:hidden;scrollbar-width:thin}
 .grid button{flex:none;width:92px}
 .grid img,#marks img{height:58px}
 #motion figure{flex:auto;height:58dvh}
 .portrait{width:50px}
 h1{font-size:20px}
 small,.note{font-size:11px}
 nav{gap:5px}
 button,select{font-size:13px;padding:7px 9px}
}
@media(max-width:520px){
 .portrait{display:none}
 .title small{letter-spacing:0}
 figcaption{font-size:11px}
 figcaption b{margin-right:4px}
 h1{font-size:18px}
}
</style>
<main>
  <header>
    <div class="title"><span class="portrait" aria-hidden="true"></span>
      <div><small>메아리 골짜기 &nbsp; / &nbsp; 레이드</small><h1>잿불룡</h1></div>
    </div>
    <nav aria-label="보기"><button id="compare" aria-pressed="true">장면 비교</button>
      <button id="animate" aria-pressed="false">동작 재생</button></nav>
  </header>
  <section id="stills">
    <div class="pair">
      <figure id="before"><figcaption><b>개선 전</b><span></span></figcaption>
        <a target="_blank" rel="noopener"><img alt="개선 전 화면"></a></figure>
      <figure id="after"><figcaption><b>개선 후</b><span></span></figcaption>
        <a target="_blank" rel="noopener"><img alt="개선 후 화면"></a></figure>
    </div>
    <aside>
      <div class="row" id="variants" hidden><label for="baseline">비교 기준</label>
        <select id="baseline"><option>초기 숲 전장</option><option>화산 전장 초안</option></select></div>
      <div class="row"><label for="size">전투 화면 크기</label><select id="size"></select></div>
      <div class="row"><h2 id="scene"></h2><nav class="nav" aria-label="장면 이동">
        <button id="prev" aria-label="이전 장면">←</button><button id="next" aria-label="다음 장면">→</button>
      </nav></div>
      <div id="shots" class="grid"></div>
      <p class="note"><span id="only" hidden>개편 후에만 촬영한 장면입니다. </span>← → 키로 장면을 바꿉니다. 화면을 누르면 원본이 새 탭에서 열립니다.</p>
    </aside>
  </section>
  <section id="motion" hidden>
    <figure><figcaption><b>잿불룡과 수호나무</b><span id="fps"></span></figcaption>
      <a id="original" target="_blank" rel="noopener"></a></figure>
    <aside>
      <nav id="chapters" hidden aria-label="구간 이동">
        <button id="fly">비행</button><button id="land">착지 · 포효</button><button id="gems">수호나무</button><button id="fire">화염 · 반사</button>
      </nav>
      <div class="row"><h2 id="position"></h2><span id="count"></span></div>
      <input id="scrub" type="range" min="0" value="0" aria-label="프레임 탐색">
      <div class="row">
        <button id="back" aria-label="이전 프레임">←</button><button id="play">재생</button>
        <button id="forward" aria-label="다음 프레임">→</button>
        <select id="speed" aria-label="재생 속도">
          <option value=".25">0.25×</option><option value=".5">0.5×</option><option value="1" selected>1×</option>
        </select>
      </div>
      <div id="marks" class="grid"></div>
      <p class="note">스페이스바로 재생하거나 멈춥니다. ← → 키로 한 프레임씩 살펴보세요.</p>
    </aside>
  </section>
</main>
<script>
const {names,before,previous,groups,frames,fps,landing,gems,split} = __DATA__;
const $ = id => document.getElementById(id);
let active = 'entrance', ids = [], group;

function thumb(parent,src,label,click) {
  const button=document.createElement('button'), img=new Image();
  img.src=src; img.alt='';
  button.append(img,label);
  button.onclick=click;
  parent.append(button);
}
function show(id,src,size) {
  const figure=$(id);
  figure.hidden=!src;
  if(!src) return;
  figure.querySelector('span').textContent=size;
  figure.querySelector('a').href=src;
  figure.querySelector('img').src=src;
}
function scene(id) {
  active=id;
  $('scene').textContent=names[id];
  const base=$('baseline').selectedIndex===1 ? previous : before;
  show('before',base?.files[id],base?.size);
  $('only').hidden=!$('before').hidden;
  show('after',group.files[id],group.size);
  Array.from($('shots').children).forEach((button,i)=>{
    button.setAttribute('aria-pressed',ids[i]===id);
    if(ids[i]===id) button.scrollIntoView({block:'nearest',inline:'nearest'});
  });
}
function resize() {
  group=groups[$('size').selectedIndex];
  ids=Object.keys(group.files);
  $('shots').replaceChildren();
  ids.forEach(id=>thumb($('shots'),group.files[id],names[id],()=>scene(id)));
  scene(ids.includes(active) ? active : ids[0]);
}
groups.forEach(g=>$('size').add(new Option(g.size)));
$('variants').hidden=!previous;
$('baseline').onchange=()=>scene(active);
$('size').onchange=resize;
$('prev').onclick=()=>step(-1);
$('next').onclick=()=>step(1);
resize();

// Keep a small sliding window of decoded frames, even for long runs.
const cache=new Map();
let index=0, playing=false, nextTime=0, target=0, raf=0;
$('chapters').hidden=!split;
$('fly').hidden=!landing;
$('gems').hidden=gems===split;
$('gems').onclick=()=>jump(gems);
$('fire').hidden=split>=frames.length;
$('fly').onclick=()=>jump(0);
$('land').onclick=()=>jump(Math.max(0,landing-Math.round(fps*0.32)));
$('fire').onclick=()=>jump(split);
function preload(i) {
  if(!cache.has(i)) {
    const img=new Image();
    img.src=frames[i]; img.alt='동작 '+(i+1)+' 프레임';
    cache.set(i,img.decode().then(()=>img,()=>null));
  }
  return cache.get(i);
}
async function seek(i) {
  target=i;
  const pending=preload(i);
  for(let n=1;n<Math.min(7,frames.length);n++) preload((i+n)%frames.length);
  for(const k of cache.keys()) if((k-i+frames.length)%frames.length>=7) cache.delete(k);
  const img=await pending;
  if(i!==target) return;
  if(!img) { stop(); $('count').textContent='프레임 읽기 실패'; return; }
  index=i;
  $('original').href=frames[i];
  $('original').replaceChildren(img);
  $('scrub').value=i;
  $('position').textContent=(i/fps).toFixed(2)+'초';
  $('count').textContent=(i+1)+' / '+frames.length+' 프레임';
  const descent=Math.max(0,landing-Math.round(fps*0.32));
  $('fly').setAttribute('aria-pressed',i<descent);
  $('land').setAttribute('aria-pressed',i>=descent && i<gems);
  $('gems').setAttribute('aria-pressed',i>=gems && i<split);
  $('fire').setAttribute('aria-pressed',i>=split);
}
function stop() {
  playing=false;
  cancelAnimationFrame(raf);
  $('play').textContent='재생';
}
function tick(time) {
  if(!playing) return;
  if(time>=nextTime && index===target) {
    const interval=1000/fps/Number($('speed').value);
    nextTime=Math.max(time,nextTime+interval);
    seek((index+1)%frames.length);
  }
  raf=requestAnimationFrame(tick);
}
function toggle() {
  if(playing) return stop();
  playing=true;
  $('play').textContent='정지';
  nextTime=performance.now()+1000/fps/Number($('speed').value);
  raf=requestAnimationFrame(tick);
}
function jump(i) { stop(); seek(i); }
function step(delta) {
  if($('motion').hidden) scene(ids[(ids.indexOf(active)+ids.length+delta)%ids.length]);
  else jump((target+frames.length+delta)%frames.length);
}
function mode(movie) {
  stop();
  $('motion').hidden=!movie;
  $('stills').hidden=movie;
  $('compare').setAttribute('aria-pressed',!movie);
  $('animate').setAttribute('aria-pressed',movie);
  if(movie && !$('original').firstChild) seek(0);
}
$('animate').hidden=frames.length<2;
$('compare').onclick=()=>mode(false);
$('animate').onclick=()=>mode(true);
$('fps').textContent=fps+' fps';
$('scrub').max=frames.length-1;
$('scrub').oninput=e=>jump(Number(e.target.value));
$('play').onclick=toggle;
$('forward').onclick=()=>step(1);
$('back').onclick=()=>step(-1);
const count=Math.min(9,frames.length);
for(let n=0;n<count;n++) {
  const i=Math.round((frames.length-1)*n/Math.max(1,count-1));
  thumb($('marks'),frames[i],(i/fps).toFixed(2)+'초',()=>jump(i));
}
document.addEventListener('visibilitychange',()=>{ if(document.hidden) stop(); });
document.addEventListener('keydown',e=>{
  if(e.altKey || e.ctrlKey || e.metaKey || e.target.tagName==='SELECT') return;
  if(e.key==='ArrowLeft' || e.key==='ArrowRight') {
    e.preventDefault();
    step(e.key==='ArrowLeft' ? -1 : 1);
  } else if(e.code==='Space' && !$('motion').hidden) {
    e.preventDefault();
    if(!e.repeat) toggle();
  }
});
</script>
</html>"""


if __name__ == "__main__":
    main()
