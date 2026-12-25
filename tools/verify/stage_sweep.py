"""이야기 스테이지 난이도 훑기: 스테이지마다 자동 조종으로 한 판씩 돌려 깼는지 · 별 · 남은 마법진 체력을 표로 남긴다.

  python tools/verify/stage_sweep.py --godot <godot 실행 파일> [--class mage] [--speed 8] [--only forest_1 forest_5]
  결과: evidence/sweep_<날짜_시각>.json + 화면에 표 (스테이지마다 evidence/<시각>/ 에 사진도 남는다)

자동 조종은 사람보다 서툴다(타워를 차례로 짓고 근처를 돈다). 용사는 90초의 정예에게 늘 죽으므로(2026-12-12 측정: 10판 모두 약 100초)
--immortal 로 용사를 안 죽게 하고 마법진이 5분을 버티는지를 본다. 그래서 이 표는 "사람이 깰 수 있나"가 아니라
난이도가 스테이지 순서대로 고르게 오르는지, 어느 스테이지에서 갑자기 벽이 생기는지를 보는 데 쓴다.
"""
import argparse, csv, json, subprocess, sys, time
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]


def stages() -> list[dict]:
    lines = [l for l in (ROOT / "data/source/stages.csv").read_text(encoding="utf-8-sig").splitlines() if l.strip() and not l.startswith("#")]
    return list(csv.DictReader(lines))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--class", dest="cls", default="mage")
    ap.add_argument("--speed", default="8")
    ap.add_argument("--only", nargs="*", default=[])
    ap.add_argument("--immortal", action="store_true", help="용사가 맞지 않게 (자동 조종이 일찍 죽는 것을 빼고 타워 · 마법진만으로 잰다)")
    ap.add_argument("--fresh", action="store_true", help="막 시작한 사람으로: 첫 용사와 기본 타워뿐, 뽑은 것 · 강화 없음")
    a = ap.parse_args()
    rows = []
    for st in stages():
        if a.only and st["id"] not in a.only:
            continue
        before = {p.name for p in (ROOT / "evidence").glob("20*") if p.is_dir()}
        subprocess.run([a.godot, "--path", ".", "res://tools/verify/verify_run.tscn", "--", f"--class={a.cls}", f"--speed={a.speed}", f"--stage={st['id']}"] + (["--immortal=1"] if a.immortal else []) + (["--fresh=1"] if a.fresh else []),
                       cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=900)
        made = sorted(p for p in (ROOT / "evidence").glob("20*") if p.is_dir() and p.name not in before)
        summary = json.loads((made[-1] / "summary.json").read_text(encoding="utf-8")) if made and (made[-1] / "summary.json").exists() else {}
        row = {"stage": st["id"], "hp_mul": float(st["hp_mul"]), "rate_mul": float(st["rate_mul"]), "victory": bool(summary.get("victory", False)),
               "stars": int(summary.get("stars", 0)), "circle_ratio": summary.get("circle_ratio"), "survived_sec": round(float(summary.get("survived_sec", 0))),
               "kills": summary.get("kills"), "errors": summary.get("errors_logged"), "evidence": made[-1].name if made else ""}
        rows.append(row)
        print(f"{row['stage']:<10} 체력×{row['hp_mul']:<4} 속도×{row['rate_mul']:<4} {'승리' if row['victory'] else '패배'}  별 {row['stars']}  마법진 {row['circle_ratio']}  "
              f"버틴 {row['survived_sec']}초  처치 {row['kills']}  오류 {row['errors']}", flush=True)
    out = ROOT / "evidence" / f"sweep_{time.strftime('%Y-%m-%d_%H%M%S')}.json"
    out.write_text(json.dumps({"class": a.cls, "speed": a.speed, "immortal": a.immortal, "fresh": a.fresh, "rows": rows}, ensure_ascii=False, indent="	") + chr(10), encoding="utf-8")
    print(f"→ {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
