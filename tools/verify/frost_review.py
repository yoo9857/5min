"""Render the local review from the physics samples and the imported sprite atlases."""
import json
import sys
from pathlib import Path
from base64 import b64encode

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"art"))
from pack_sheets import grid_sheet

ROOT = Path(__file__).resolve().parents[2]
FOREST = "--forest" in sys.argv
OUT = ROOT / ("evidence/chapter1/motion" if FOREST else "evidence/chapter2/foes")


def phase_path(sequence, sample):
    """Resolve returning poses, even when the first pose is seen on both wing strokes."""
    candidates = [[i] for i, key in enumerate(sequence) if key == sample[0]]
    for key in sample[1:]:
        for path in candidates[:]:
            current = path[-1]
            following = (current + 1) % len(sequence)
            if key == sequence[current]:
                path.append(current)
            elif key == sequence[following]:
                path.append(following)
            else:
                candidates.remove(path)
    assert len(candidates) == 1, (sequence, sample)
    return candidates[0]


def anchor(pose):
    _, _, sx, sy, dx, dy = pose
    return complex(sx*dx, sy*dy)


def build():
    report = json.loads((OUT/"checks.json").read_text(encoding="utf-8"))
    poses = json.loads((OUT/"poses.json").read_text(encoding="utf-8"))
    assert not report["issues"] and not report["errors"] and report["hits"] == 40
    assert len(poses) == 4*report["duration"] and len(report["actors"]) == 10
    for i, actor in enumerate(report["actors"]):
        key = actor["key"]
        folder = ROOT/("art/sprites" if FOREST else "art/sprites/frost")/key
        info = json.loads((folder/(key+".json")).read_text(encoding="utf-8"))
        actor["size"] = info["atlas"]["cell"]
        actor["columns"] = info["atlas"]["columns"]
        actor["src"] = "data:image/png;base64,"+b64encode(grid_sheet(folder/(key+".json"))).decode()
        sampled = set(p[i][0] for p in poses)
        if FOREST:
            assert len(actor["plants"]) == 16 and len(set(actor["plants"])) == 12, key
            sampled.update(actor["plants"])
            if key in ("orc_elite", "golem_boss"):
                assert len(set(actor["restarts"])) == 18, key
                sampled.update(actor["restarts"])
        assert sampled == set(range(info["frame_count"])), key
        if FOREST:
            actor["original"] = "data:image/png;base64,"+b64encode((folder/"frame_00.png").read_bytes()).decode()
            actor["steps"] = []
            actor["phase"] = []
            actor["paths"] = []
            for heading, direction in enumerate(("side","up","side","down")):
                anims = info["anims"]
                walk = anims["walk_"+direction]["frames"]
                assert len(set(walk))==6
                sequence = anims.get("stride_"+direction,anims["walk_"+direction])["frames"]
                assert sequence[::len(sequence)//6]==walk
                assert max(info["frame_w"] * actor["columns"], info["frame_h"] * ((info["frame_count"]+actor["columns"]-1)//actor["columns"]))<=4096
                start = heading*report["duration"]
                sample = [p[i][0] for p in poses[start:start+report["contact"]-22]]
                assert set(sample)==set(sequence), (key,direction)
                path = phase_path(sequence, sample)
                assert all((b-a)%len(sequence) in (0,1) for a,b in zip(path,path[1:])), (key,direction)
                assert poses[start+report["contact"]][i][0]==anims["attack_"+direction]["frames"][0]
                stop = next(k for k in range(1,len(path)) if path[k]==path[0] and path[k-1]!=path[0])
                actor["steps"].append(stop)
                contact = start + report["contact"]
                # Measure visual offsets independently from the movement of the collision body.
                assert abs(anchor(poses[contact][i])-anchor(poses[contact-1][i])) < 0.025, (key,direction)
                load = anims["load_"+direction]["frames"]
                steps = (36 if direction=="side" else 18) if key=="golem_boss" else 12
                assert len(sequence) == len(set(sequence)) == steps
                assert len(load) == len(set(load)) == {"orc_elite":10,"golem_boss":10,"goblin":6}.get(key,5)
                strike = anims["attack_"+direction]["frames"]
                length = {"thorn_snail":5,"lantern_jelly":5,"iron_pangolin":10,"orc_elite":10}.get(key,7)
                if key=="golem_boss" and direction=="up":
                    length = 10
                assert len(strike) == len(set(strike)) == length
                section = [p[i][0] for p in poses[contact-23:start+report["duration"]]]
                order = [k for n,k in enumerate(section) if not n or k != section[n-1]]
                at = order.index(load[1]) - 1
                assert at > 0 and order[at-1] in anims["plant_"+direction]["frames"], (key,direction,order)
                expected = load + strike
                assert order[at:at+len(expected)] == expected, (key,direction,order)
                if "restarts" in actor:
                    resume = anims["resume_"+direction]["frames"]
                    assert len(set(resume)) == 6
                    tail = order[at+len(expected):]
                    assert tail[:3] in (resume[:3], resume[3:]) and tail[3] in sequence, (key,direction,tail)
                plant = anims["plant_"+direction]["frames"]
                actor["phase"].append(next(t for t in range(report["contact"]) if poses[start+t][i][0] in plant))
                actor["paths"].append(sequence)
            continue
        if key in ("hare", "owl", "boar", "kobold", "belfry"):
            for heading, direction in enumerate(("side", "up", "side", "down")):
                walk = info["anims"]["walk_"+direction]["frames"]
                assert len(set(walk)) == len(walk) == 6
                if key=="belfry" and direction=="side":
                    tween = info["anims"]["stride_side"]["frames"]
                    assert tween[::4] == walk
                    walk = tween
                start = heading * report["duration"]
                # 골렘의 측면 준비 자세는 타격 16틱 전부터 시작한다.
                windup = 16 if key=="belfry" and direction=="side" else 14
                cycle = [p[i][0] for p in poses[start:start+report["contact"]-windup]]
                if windup == 16:
                    assert poses[start+len(cycle)][i][0] == info["anims"]["load_side"]["frames"][0]
                assert set(cycle) == set(walk), (key, direction, cycle)
                assert all((walk.index(b)-walk.index(a))%6 in (0,1) for a,b in zip(cycle,cycle[1:])), key
    payload = json.dumps([report,poses],ensure_ascii=False,separators=(",",":"))
    page = PAGE
    if FOREST:
        assert report["waves"]==90
        page = Path(__file__).with_name("forest_review.html").read_text(encoding="utf-8")
    (OUT/"review.html").write_text(page.replace("__DATA__",payload),encoding="utf-8")


PAGE = """<!doctype html><html lang="ko"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>설원 마물 · 동작 검토</title><style>
*{box-sizing:border-box}body{background:#0d1927;color:#f4efdb;font:16px/1.52 'Malgun Gothic',sans-serif;margin:0}main{max-width:1180px;padding:24px;margin:auto}
small,a{color:#90dcca}h1{margin:.2em 0 .7em;font-size:clamp(26px,4vw,36px)}#layout{display:grid;grid-template-columns:1.5fr 1fr;gap:24px}canvas{width:100%;border-radius:18px;background:radial-gradient(#365677,#15293e)}
nav,section,footer{display:flex;flex-wrap:wrap;gap:8px;margin:12px 0}button{background:#1c344d;color:#d7e6f0;font:bold 15px inherit;border:1px solid #34506a;border-radius:10px;padding:12px 16px;cursor:pointer}button[aria-pressed=true]{background:#a2ebdd;color:#102532}button:hover{border-color:#d8ce98}
input{width:100%;accent-color:#ffce74}output{color:#ffce74}#list button{min-width:45%;display:flex;align-items:center;gap:7px;text-align:left;flex:1}footer{gap:18px}b{font-size:21px}p{color:#a1b3c7} @media(max-width:740px){#layout{grid-template-columns:1fr}main{padding:14px}button{padding:10px}#list button{font-size:13px}}
</style><main><small>CHAPTER 02　 /　 얼어붙은 고개</small><h1>설원 마물 10종의 이동과 공격</h1>
<div id="layout"><div><canvas width="780" height="550"></canvas><input type="range" min="0" value="0" aria-label="동작 시점">
<section><button id="play">일시정지</button><button id="loop" aria-pressed="false">이동만 반복</button><button id="contact">타격 순간</button><button id="back">이전 프레임</button><button id="next">다음 프레임</button><output></output></section>
<nav id="direction"></nav><nav id="rate"></nav></div><div><b>대표 마물</b><nav id="list"></nav><p>전투에서 기록한 위치와 자세를 같은 크기로 맞춰 보여 줍니다. 각 방향에서 1.60초에 피해가 들어갑니다. 슬라이더를 움직이면 한 프레임씩 확인할 수 있습니다.</p></div></div>
<footer><a href="frost.mp4">전체 영상</a><a href="../review.html">전장 비교</a><a href="field_10.png">정상 배치</a></footer></main>
<script>
const [m,poses]=__DATA__,q=s=>document.querySelector(s),ctx=q("canvas").getContext("2d"),timeline=q("input");
let index=9,d=0,time=0,run=true,speed=1,last=performance.now(),loop=false;timeline.max=m.duration-1;
function toggleLoop(v){loop=v;q("#loop").setAttribute("aria-pressed",v)}
q("#loop").onclick=()=>{toggleLoop(!loop);time=0;run=true;q("#play").textContent="일시정지"};
const imgs=m.actors.map(a=>{const image=new Image();image.src=a.src;return image});
function group(target,items,active,fn){items.forEach((name,i)=>{const b=document.createElement("button");b.textContent=name;b.setAttribute("aria-pressed",i===active);b.onclick=()=>{for(const a of q(target).children)a.setAttribute("aria-pressed",a===b);fn(i)};q(target).append(b)})}
group("#direction",["오른쪽","위쪽","왼쪽","아래쪽"],d,i=>{d=i});
group("#rate",["0.25배","0.5배","1배"],2,i=>speed=[.25,.5,1][i]);
group("#list",m.actors.map((a,i)=>"2-"+(i+1)+"　"+a.name),index,i=>index=i);
function pause(t){toggleLoop(false);run=false;time=(t+m.duration)%m.duration;q("#play").textContent="재생"}
q("#contact").onclick=()=>pause(m.contact);q("#back").onclick=()=>pause(Math.floor(time)-1);q("#next").onclick=()=>pause(Math.floor(time)+1);
q("#play").onclick=()=>{run=!run;q("#play").textContent=run?"일시정지":"재생"};timeline.oninput=()=>pause(+timeline.value);
function draw(now){
 if(run)time=(time+Math.min(70,now-last)*.001*m.fps*speed)%(loop?(index===9?70:76):m.duration);last=now;
 const f=Math.floor(time),a=m.actors[index],image=imgs[index],[w,h]=a.size,[k,flip,sx,sy,dx,dy]=poses[d*m.duration+f][index];
 const travel=loop?0:Math.min(f/m.contact,1)-.5;
 const x=390+[1,0,-1,0][d]*travel*(index===9?60:168),y=450+[0,-1,0,1][d]*travel*60;
 const base=Math.min(266,374*h/w),width=base*sx*w/h,height=base*sy;
 ctx.clearRect(0,0,780,550);ctx.fillStyle="#0d2035";ctx.beginPath();ctx.ellipse(x,y,114,23,0,0,7);ctx.fill();
 ctx.save();ctx.translate(x+dx*width*h/w,y-dy*height);if(flip)ctx.scale(-1,1);
 if(image.naturalWidth)ctx.drawImage(image,k%4*w,Math.floor(k/4)*h,w,h,-width/2,-height,width,height);ctx.restore();
 ctx.fillStyle="#eeeee3";ctx.font="bold 27px sans-serif";ctx.fillText(a.name,28,46);
 ctx.fillStyle="#ffce74";ctx.fillText(f<m.contact-(index===9?16:7)?"이동":f<m.contact?"준비":f<m.contact+(index===9?12:7)?"타격":"복귀",690,46);
 timeline.value=f;q("output").textContent=(f/m.fps).toFixed(2)+"초";requestAnimationFrame(draw)
}requestAnimationFrame(draw);
</script></html>"""

if __name__ == "__main__":
    build()
