"""밸런스 디렉터의 계기판 (지침서: docs/BALANCE.md).

  python tools/balance.py report [forest_3 …]      # 장부: 스테이지마다 마릿수 · 골드 · 체력이 30초마다 얼마나 나오나 (5초)
  python tools/balance.py check                    # 규칙에 어긋난 곳만. 어긋나면 종료 코드 1 (시험 balance 가 같은 규칙을 본다)
  python tools/balance.py sim [forest_3 …] [--seeds 1,2,3] [--player typical|beginner|legend] [--level N] [--jobs 10]
                                                   # 기준 선수가 실제로 5분을 싸운 결과와 목표 범위 비교 → evidence/balance/<시각>.json
  python tools/balance.py endless [--player …] [--seeds 1,2,3] [--rings 40] [--jobs 6] [--set endless.hp_growth=1.2 …] [--no-build]
                                                   # 무한 모드를 기준 선수 셋이 끝날 때까지 싸운 결과. 고리마다 화력 · 들어온 체력 · 골드 · 수호석 · 마릿수 → evidence/balance/endless_<시각>.json
                                                   # 한 판 1 ~ 5분 (고리 12까지 1분 안팎). --set 은 balance.json 의 값을 그 판에서만 바꾼다
  python tools/balance.py dps                      # DPS 장부 화면: 타워 · 용사의 DPS 와 스테이지가 요구하는 DPS → evidence/balance/dps.html
  python tools/balance.py ladder                   # 기준 선수의 강화 단계가 코인으로 될 만한지

표(data/source/*.csv)를 고쳤으면 report · check · sim 모두 데이터 빌드를 먼저 한다.
"""
import argparse, csv, json, math, os, shutil, statistics, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dev_run import ROOT, find_godot  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8", errors="replace", line_buffering=True)
TARGETS = json.loads((ROOT / "tests/balance_targets.json").read_text(encoding="utf-8"))
## 한 판에 보통 1 ~ 2분. PC 가 바쁘면 몇 배로 늘어난다 → 넉넉히, 그래도 넘으면 멈춘 것으로 본다
RUN_LIMIT_SEC = 600


def godot(exe, *args, env=None, limit=90):
    out = subprocess.run([exe, "--headless", "--path", str(ROOT), *args], capture_output=True, timeout=limit, env=env)
    return out.stdout.decode("utf-8", "replace") + out.stderr.decode("utf-8", "replace")


def marked(text, word):
    return [json.loads(line[len(word) + 1:]) for line in text.splitlines() if line.startswith(word + " ")]


def build(exe):
    out = godot(exe, "--script", "res://tools/build_data.gd")
    if "빌드 완료" not in out:
        sys.exit("데이터 빌드 실패\n" + "\n".join(line for line in out.splitlines() if "ERROR" in line or "✗" in line)[:3000])


def book(exe):
    build(exe)
    out = godot(exe, "res://tools/verify/balance_report.tscn")
    found = marked(out, "BALANCE")
    if not found:
        sys.exit("장부를 만들지 못함\n" + out[-2000:])
    return found[0]


def report(exe, only):
    data = book(exe)
    print("스테이지  마릿수 골드(목표)  체력 합(목표)  보스   못 닿음 | 30초마다 나오는 체력(천) | 종마다 체력 몫 %")
    for s in data["sheets"]:
        if only and s["stage"] not in only:
            continue
        goal = TARGETS["stages"][s["stage"]]
        total = s["hp"] + s["boss_hp"] + s["late"]
        kinds = " ".join(f"{k}:{v['hp'] / total * 100:.0f}" for k, v in sorted(s["kinds"].items(), key=lambda x: -x[1]["hp"]))
        print(f"{s['code']:<6} {s['count']:>6} {s['gold']:>5.0f}({goal['gold']}) {s['hp'] / 1000:>6.1f}k({goal['hp_k']}) {s['boss_hp'] / 1000:>6.1f}k {s['late'] / (s['hp'] + s['late']) * 100:>4.0f}% | "
              + " ".join(f"{x / 1000:4.1f}" for x in s["hp_by"]) + f" | {kinds}")
    return finish(data["problems"])


def dps(exe):
    """피해 공식(tests/dps_book.gd)으로 셈한 타워 · 용사 DPS 와 스테이지가 요구하는 DPS 를 웹 화면 하나로 그린다"""
    build(exe)
    found = marked(godot(exe, "res://tools/verify/balance_report.tscn", "--", "dps"), "DPS")
    if not found:
        sys.exit("DPS 장부를 만들지 못함")
    page = (ROOT / "tools/verify/dps_page.html").read_text(encoding="utf-8")
    data = json.dumps(found[0] | {"made": time.strftime("%Y-%m-%d %H:%M")}, ensure_ascii=False).replace("<", "\\u003c")
    path = ROOT / "evidence/balance/dps.html"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(page.replace("/*DATA*/null", data), encoding="utf-8", newline="\n")
    print(f"DPS 장부 → {path}")
    return 0


def finish(problems):
    for p in problems:
        print("✗ " + p)
    print("규칙 통과" if not problems else f"규칙 위반 {len(problems)}건")
    return 1 if problems else 0


def play(exe, who, stage, level, seed):
    """한 판. 저장 폴더를 판마다 따로 둔다 (같이 쓰면 강화 단계가 섞인다)"""
    home = tempfile.mkdtemp(prefix="balance_")
    try:
        out = godot(exe, "--fixed-fps", "30", "res://tools/verify/survival.tscn", "--", str(seed), "/".join([who["hero"], stage, str(level), who["weapon"], who["towers"]]),
                    env=os.environ | {"APPDATA": home, "LOCALAPPDATA": home}, limit=RUN_LIMIT_SEC)
        found = marked(out, "SURVIVAL")
        if not found:
            return {"stage": stage, "seed": seed, "error": out[-800:]}
        ran = found[0]
        asked = {"hero": who["hero"], "stage": stage, "seed": seed, "level": level, "weapon": who["weapon"] or ran["weapon"]}
        wrong = {k: (v, ran.get(k)) for k, v in asked.items() if ran.get(k) != v}
        return {"stage": stage, "seed": seed, "error": f"시킨 조건과 다르게 돌았다 (시킨 것, 돈 것): {wrong}"} if wrong else ran
    except subprocess.TimeoutExpired:
        return {"stage": stage, "seed": seed, "error": "시간 초과"}
    finally:
        shutil.rmtree(home, ignore_errors=True)


def verdict(goal, runs, asked):
    """(표시, 남은 수호석의 가운데 값). 이긴 판의 비율과 가운데 값이 목표 범위 안인가. 못 돈 판이 있으면 판정하지 않는다"""
    wins = sum(r["win"] for r in runs)
    left = statistics.median(r["stone"] / 20 if r["win"] else 0 for r in runs)
    if len(runs) < asked:
        return "? 빠짐", left
    low, high = goal["stone"]
    if wins < len(runs) * goal.get("win", 1.0) - 1e-6:
        return "▲ 어렵다", left
    if statistics.median(r["skipped"] / max(1, r["skipped"] + r["kills"]) for r in runs) > TARGETS["rules"]["skipped"]:
        return "■ 막힘", left
    return ("▲ 어렵다" if left < low else "▼ 쉽다" if left > high else "○"), left


def sim(exe, args):
    build(exe)
    stages = args.stages or list(TARGETS["stages"])
    seeds = [int(x) for x in args.seeds.split(",")]
    who = TARGETS["players"][args.player]
    level = lambda st: args.level if args.level is not None else who.get("level", TARGETS["stages"][st]["level"])
    began = time.time()
    with ThreadPoolExecutor(args.jobs) as pool:
        jobs = [(st, pool.submit(play, exe, who, st, level(st), seed)) for seed in seeds for st in stages]
        runs = [(st, job.result()) for st, job in jobs]
    failed = [r for _, r in runs if "error" in r]
    for r in failed:
        print(f"✗ {r['stage']} 씨앗 {r['seed']}: 끝까지 돌지 못함 — {r['error'][-300:]}")
    print(f"선수 {args.player}: {who} — 목표 범위는 typical 의 것")
    print("스테이지 강화 | 이김 · 수호석 %(목표) | 피격 용사 쓰러짐 | 첫 탑 탑 수 골드 | 보스 남은 체력 · 잡은 때(300초 뒤 = 결전) | 동시 최대 · 막힘 | 수호석을 깎은 것")
    rows, off = [], 0
    for st in stages:
        mine = [r for s, r in runs if s == st and "error" not in r]
        if not mine:
            continue
        goal = TARGETS["stages"][st]
        mark, left = verdict(goal, mine, len(seeds))
        off += mark != "○"
        mid = lambda pick: statistics.median(pick(r) for r in mine)
        hurt = {}
        for r in mine:
            for k, v in r["stone_by"].items():
                hurt[k] = hurt.get(k, 0) + v / len(mine)
        downs = [f"{r['sec']:.0f}초" for r in mine if r["end"] == "hero"] + [f"돌{r['sec']:.0f}초" for r in mine if r["end"] == "stone"]
        kills = [f"{r['boss']['dead']:.0f}" for r in mine if r["boss"]["dead"] > 0]
        print(f"{st:<10} +{level(st)} | {sum(r['win'] for r in mine)}/{len(mine)} · {left:3.0f} {str(goal['stone']):<10} {mark:<6} | {mid(lambda r: r['hits']):>3.0f} {' '.join(downs) or '-':<10} | "
              f"{mid(lambda r: r['build'][0][0] if r['build'] else 300):>3.0f}초 {mid(lambda r: len(r['build'])):>2.0f} {mid(lambda r: r['gold']):>5.0f} | {mid(lambda r: r['boss']['left']) * 100:>3.0f}% {' '.join(kills) or '-':<12} | "
              f"{mid(lambda r: r['peak']):>3.0f} {mid(lambda r: r['skipped']):>3.0f} | " + " ".join(f"{k}:{v:.0f}" for k, v in sorted(hurt.items(), key=lambda x: -x[1])[:4]))
        rows.append({"stage": st, "level": level(st), "verdict": mark, "stone": left, "runs": mine})
    folder = ROOT / "evidence/balance"
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / (time.strftime("%m%d_%H%M%S") + ".json")
    path.write_text(json.dumps({"player": args.player, "seeds": seeds, "rows": rows}, ensure_ascii=False), encoding="utf-8")
    print(f"목표 밖 {off} / {len(rows)} · {time.time() - began:.0f}초 → {path.relative_to(ROOT).as_posix()}")
    return 1 if off or failed else 0


STRIKES = {"pierce": "찌", "slash": "베", "crush": "부", "magic": "마", "skill": "기술", "": "얼음"}


def night(exe, name, seed, args):
    """무한 모드 한 판. 시간이 다 되면 그때까지의 고리만 쓴다"""
    who, plan = TARGETS["players"][name], TARGETS["endless"]["players"][name]
    level = args.level if args.level is not None else plan["level"]
    extra = [f"{k}={plan[k]}" for k in ("skill", "parts") if k in plan] + args.set
    home = tempfile.mkdtemp(prefix="balance_")
    late = False
    try:
        out = godot(exe, "--fixed-fps", "30", "res://tools/verify/endless_sim.tscn", "--", str(seed), str(args.rings),
                    "/".join([who["hero"], "endless", str(level), who["weapon"], who["towers"]]), *extra,
                    env=os.environ | {"APPDATA": home, "LOCALAPPDATA": home}, limit=args.limit)
    except subprocess.TimeoutExpired as stopped:
        out, late = (stopped.stdout or b"").decode("utf-8", "replace"), True
    finally:
        shutil.rmtree(home, ignore_errors=True)
    rings, ran = marked(out, "RING"), marked(out, "SURVIVAL")
    broken = [line for line in out.splitlines() if "SCRIPT ERROR" in line]
    if not rings or broken or not (ran or late):
        return {"player": name, "seed": seed, "error": (broken or [out[-800:]])[0]}
    last = ran[0] if ran else {"end": "time", "ring": rings[-1]["ring"], "sec": rings[-1]["ring"] * 60, "stone_by": {}, "by": {}, "cards": [], "towers": {}, "build": [], "bosses": [], "rifts": []}
    return {"player": name, "seed": seed, "level": level, "rings": rings} | {k: last[k] for k in ("end", "ring", "sec", "stone_by", "by", "cards", "towers", "build", "bosses", "rifts")}


def endless(exe, args):
    if not args.no_build:
        build(exe)
    names = [args.player] if args.player else ["beginner", "typical", "legend"]
    seeds = [int(x) for x in args.seeds.split(",")]
    began = time.time()
    with ThreadPoolExecutor(args.jobs) as pool:
        runs = [job.result() for job in [pool.submit(night, exe, name, seed, args) for name in names for seed in seeds]]
    off = 0
    ends = {"hero": "용사", "stone": "돌", "cap": "상한", "time": "시간"}
    for name in names:
        mine = [r for r in runs if r["player"] == name and "error" not in r]
        for r in (r for r in runs if r["player"] == name and "error" in r):
            print(f"✗ {name} 씨앗 {r['seed']}: {r['error'][-300:]}")
        if not mine:
            continue
        low, high = TARGETS["endless"]["players"][name]["ring"]
        middle = statistics.median(r["ring"] for r in mine)
        ruled = lambda ring: "▲ 어렵다" if ring < low else "▼ 쉽다" if ring > high else "○"
        longest = statistics.median(math.inf if r["end"] in ("cap", "time") else r["ring"] for r in mine)
        mark = "? 빠짐" if len(mine) < len(seeds) else ruled(middle) if ruled(middle) == ruled(longest) else "? 덜 쟀다 (상한 · 시간에 걸린 판)"
        off += mark != "○"
        print(f"\n== {name} +{mine[0]['level']}: 고리 {middle:.0f} (목표 {low} ~ {high}) {mark} | " + " · ".join(f"{r['ring']} {ends.get(r['end'], r['end'])}" for r in mine)
              + " | 수호석을 깎은 것 " + " ".join(f"{k}:{v:.0f}" for k, v in sorted(mine[0]["stone_by"].items(), key=lambda x: -x[1])[:5]))
        print("고리 판 | 탑 카드 | 화력/초 들어온/초 준/초 압력 | 방식마다 몫 % | 일하는 탑 | 번 골드 남은 골드 | 수호석 % 깎임 · 용사 % 맞음 | 마릿수 평균 최대 막힘")
        for n in range(1, max(r["rings"][-1]["ring"] for r in mine) + 1):
            rows = [row for r in mine for row in r["rings"] if row["ring"] == n]
            mid = lambda pick: statistics.median(pick(row) for row in rows)
            ways = {k: sum(row["dealt"].get(k, 0) for row in rows) for k in STRIKES}
            print(f"{n:>4} {len(rows):>2} | {mid(lambda r: sum(r['built'].values())):>3.0f} {mid(lambda r: r['cards']):>3.0f} | {mid(lambda r: r['power']):>6.0f} {mid(lambda r: r['came'] / r['sec']):>6.0f} "
                  f"{mid(lambda r: sum(r['dealt'].values()) / r['sec']):>6.0f} {mid(lambda r: r['came'] / r['sec'] * (1 + r['armor'] / 100) / max(1, r['power'])) * 100:>4.0f}% | "
                  + " ".join(f"{STRIKES[k]}{v / max(1, sum(ways.values())) * 100:.0f}" for k, v in ways.items() if v) + f" | {mid(lambda r: r['busy']) * 100:>3.0f}% | "
                  f"{mid(lambda r: r['gold']):>4.0f} {mid(lambda r: r['purse']):>5.0f} | {mid(lambda r: r['stone']):>3.0f} {mid(lambda r: r['lost']):>5.0f} · {mid(lambda r: r['hp']):>3.0f} {mid(lambda r: r['hits']):>3.0f} | "
                  f"{mid(lambda r: r['alive']):>3.0f} {mid(lambda r: r['peak']):>3.0f} {mid(lambda r: r['skipped']):>3.0f}")
        for kind, title in (("bosses", "보스"), ("rifts", "틈")):
            for n in sorted({x["ring"] for r in mine for x in r[kind]}):
                rows = [x for r in mine for x in r[kind] if x["ring"] == n]
                if kind == "bosses":
                    fell = [x["dead"] - x["born"] for x in rows if x["dead"] >= 0]
                    print(f"{title} {n:>2}: {rows[0]['id']} 체력 {rows[0]['hp']} · 쓰러뜨린 판 {len(fell)}/{len(rows)}" + (f" · {statistics.median(fell):.0f}초" if fell else "")
                          + f" · 그동안 깎인 수호석 {statistics.median(x['lost'] for x in rows):.0f}")
                else:
                    print(f"{title} {n:>2}: 닫은 틈 {sum(x['sealed'] for x in rows)}/{len(rows)} · 문지기 체력(방어 뒤) {statistics.median(x['hp'] for x in rows):.0f} · 닿은 화력 {statistics.median(x['hp'] * x['done'] / max(1, x['sec']) for x in rows):.0f}/초")
    folder = ROOT / "evidence/balance"
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / (time.strftime("endless_%m%d_%H%M%S") + ".json")
    path.write_text(json.dumps({"seeds": seeds, "set": args.set, "runs": runs}, ensure_ascii=False), encoding="utf-8")
    print(f"\n목표 밖 {off} / {len(names)} · {time.time() - began:.0f}초 → {path.relative_to(ROOT).as_posix()}")
    return 1 if off or any("error" in r for r in runs) else 0


def table(name):
    lines = (ROOT / f"data/source/{name}.csv").read_text(encoding="utf-8-sig").splitlines()
    return list(csv.DictReader(line for line in lines if not line.startswith("#")))


def ladder():
    """스테이지마다 한 번씩만 깬 사람이 전투로 번 코인과, 보통 선수의 강화(영웅 용사 + 희귀 무기)에 드는 코인. 우편 · 출석 · 미션은 빼고 센다"""
    enhance = json.loads((ROOT / "data/config/balance.json").read_text(encoding="utf-8"))["enhance"]
    price = lambda level: sum(round(enhance["coin_base"][grade] * enhance["coin_growth"] ** k) for grade in ("epic", "rare") for k in range(level))
    coins = 0
    for row in table("stages"):
        goal = TARGETS["stages"].get(row["id"])
        if goal is None:
            continue
        print(f"{row['id']:<10} 가진 코인 {coins:>6} · 기준 +{goal['level']} 에 드는 코인 {price(goal['level']):>5}  {'○' if coins >= price(goal['level']) else '✗ 모자란다'}")
        coins += int(row["reward"]) + goal["gold"]
    print("겹치기: +" + " · +".join(f"{k} 에는 같은 물건 {v}개" for k, v in enhance["dupes"].items()) + " 더 필요")
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=["report", "check", "sim", "endless", "dps", "ladder"])
    ap.add_argument("stages", nargs="*")
    ap.add_argument("--seeds", default="1,2,3")
    ap.add_argument("--level", type=int, help="기준 선수의 강화 단계 대신 (한 단계 낮춰 보면 벽이 보인다)")
    ap.add_argument("--player", choices=list(TARGETS["players"]), help="기본: sim 은 typical, endless 는 상위 선수를 뺀 셋")
    ap.add_argument("--jobs", type=int, help="나란히 도는 판 (기본: sim 10, endless 6)")
    ap.add_argument("--rings", type=int, default=40, help="무한 모드를 멈추는 고리")
    ap.add_argument("--limit", type=int, default=900, help="무한 모드 한 판의 실제 시간 상한(초)")
    ap.add_argument("--set", action="append", default=[], metavar="키=값", help="무한 모드: balance.json 의 값을 이번 판에서만")
    ap.add_argument("--no-build", action="store_true", help="무한 모드: 데이터 빌드를 건너뛴다")
    ap.add_argument("--godot")
    args = ap.parse_args()
    args.jobs = args.jobs or (6 if args.what == "endless" else max(1, min(10, (os.cpu_count() or 4) - 2)))
    if args.what == "sim":
        args.player = args.player or "typical"
    unknown = [s for s in args.stages if s not in TARGETS["stages"]]
    if unknown:
        sys.exit("모르는 스테이지: " + ", ".join(unknown))
    if args.what == "ladder":
        sys.exit(ladder())
    exe = find_godot(args.godot)
    if args.what == "dps":
        sys.exit(dps(exe))
    if args.what == "endless":
        sys.exit(endless(exe, args))
    sys.exit(sim(exe, args) if args.what == "sim" else report(exe, args.stages) if args.what == "report" else finish(book(exe)["problems"]))


if __name__ == "__main__":
    main()
