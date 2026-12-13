"""돌아가는 아이콘 (동전처럼 세로축으로 도는 것)의 프레임을 만든다. 지시문은 art/ui/prompts.json 의 "spins".

  python tools/art/gen_spin.py generate <이름> [--force] [--engine agy|codex]   # 반 바퀴의 앞 절반(정면 → 옆날) 시트 한 장 → art/ui/raw/spin_<이름>.png
  python tools/art/gen_spin.py process  <이름>                                  # 시트 → art/ui/icons/<이름>_spin/frame_NN.png (+ spin.json)

앞뒤가 같은 물건은 정면 → 옆날까지만 그리면 된다: 나머지는 그 그림을 좌우로 뒤집어 거꾸로 이어 붙인다(옆날 → 정면).
그래서 생성 그림은 frames 장(기본 5: 정면 · 조금 · 반쯤 · 거의 옆 · 옆날)이고, 게임이 트는 한 바퀴는 2 × (frames − 1) 장이다.
AI 는 "같은 동전을 각도만 바꿔" 그릴 때 장마다 크기 · 무늬가 조금씩 달라진다 → process 가 모든 장의 키를 정면 그림에 맞추고,
너비가 장 순서대로 줄어드는지(돌아가는 것처럼 보이는지) 검사한다. 게임(IconView)은 <이름>_spin 폴더가 있으면 그 프레임을 돌린다.
"""
import argparse, json, os, subprocess, sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "art/ui"
sys.path.insert(0, str(Path(__file__).parent))
from slice_sprites import chroma_key  # noqa: E402

FRAME_SIZE = 256
## 그림 사이로 보는 빈 세로줄 수 (px), 프레임 안쪽 여백 비율
SHEET_GAP = 14
## 터지는 이펙트는 빛살 끝이 이웃 장 가까이까지 뻗는다 → 더 좁은 틈도 경계로 본다 (진한 부분만 보므로 안전)
BURST_GAP = 6
FILL = 0.92


def spec(name: str) -> dict:
    spins = json.loads((BASE / "prompts.json").read_text(encoding="utf-8")).get("spins", {})
    if name not in spins:
        sys.exit(f"art/ui/prompts.json spins 에 '{name}' 이 없다 (있는 것: {' '.join(spins) or '없음'})")
    return spins[name]


def raw_path(name: str) -> Path:
    return BASE / "raw" / f"spin_{name}.png"


def generate(name: str, force: bool, engine: str) -> int:
    item = spec(name)
    out = raw_path(name)
    if out.exists() and not force:
        print(f"이미 있음: {out.relative_to(ROOT)} (다시 뽑으려면 --force)")
        return 0
    cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), item["prompt"], "--kind", "icons", "--aspect", "landscape", "--engine", engine]
    if item.get("ref") and (ROOT / item["ref"]).exists():
        cmd += ["--ref", str(ROOT / item["ref"])]
    r = subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(((r.stdout or "") + (r.stderr or "")).strip().splitlines()[-1])
    return r.returncode


def merge_scattered(runs: list, sheet: np.ndarray, count: int) -> list:
    """터지는 이펙트의 끝 장은 흩어진 조각(반짝이)이라 빈 세로줄로 나누면 여러 덩이가 된다.
    → 덩이가 count 보다 많으면, 이웃한 두 덩이 중 그림이 있는 세로줄이 가장 적은 쌍부터 합친다 (작은 조각끼리 먼저 붙는다)."""
    filled = (sheet[:, :, 3] > 40).any(axis=0)
    runs = list(runs)
    while len(runs) > count:
        ink = [int(filled[a:b + 1].sum()) for a, b in runs]
        i = min(range(len(runs) - 1), key=lambda k: ink[k] + ink[k + 1])
        runs[i:i + 2] = [(runs[i][0], runs[i + 1][1])]
    return runs


def process(name: str) -> int:
    item = spec(name)
    count = int(item.get("frames", 5))
    src = raw_path(name)
    if not src.exists():
        sys.exit(f"원본 없음 → python tools/art/gen_spin.py generate {name}")
    sheet = np.array(chroma_key(Image.open(src), despill=True).convert("RGBA"))
    ## 빛 번짐처럼 옅은 가장자리가 그림 사이를 잇지 않게, 진한 부분만 보고 나눈다 (burst)
    solid = 160 if item.get("kind") == "burst" else 40
    cols = np.nonzero((sheet[:, :, 3] > solid).any(axis=0))[0]
    runs, start = [], cols[0]
    for a, b in zip(cols, cols[1:]):
        if b - a > (BURST_GAP if item.get("kind") == "burst" else SHEET_GAP):
            runs.append((start, a))
            start = b
    runs.append((start, cols[-1]))
    burst = item.get("kind") == "burst"
    if burst:
        runs = merge_scattered(runs, sheet, count)
    if len(runs) != count:
        print(f"!! {name}: 그림이 {len(runs)}개 (필요 {count}) — 다시 생성 (generate {name} --force)")
        return 1
    parts = []
    for a, b in runs:
        part = sheet[:, a:b + 1]
        ys = np.nonzero((part[:, :, 3] > 40).any(axis=1))[0]
        parts.append(Image.fromarray(part[ys[0]:ys[-1] + 1]))
    face_h = parts[0].height
    biggest = max(max(im.size) for im in parts)
    frames = []
    for im in parts:
        if burst:  # 터지는 이펙트: 장마다 크기가 다른 것이 곧 움직임 → 가장 큰 장이 프레임에 맞게 모두 같은 배율로
            scale = FRAME_SIZE * FILL / biggest
        else:      # 도는 물건: 모든 장의 키를 정면 그림에 맞춘다 (장마다 크기가 흔들리는 것을 없앤다)
            k = face_h / im.height
            im = im.resize((max(1, round(im.width * k)), face_h), Image.LANCZOS)
            scale = FRAME_SIZE * FILL / max(parts[0].width, face_h)
        im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
        canvas = Image.new("RGBA", (FRAME_SIZE, FRAME_SIZE), (0, 0, 0, 0))
        canvas.alpha_composite(im, ((FRAME_SIZE - im.width) // 2, (FRAME_SIZE - im.height) // 2))
        frames.append(canvas)
    widths = [f.getbbox()[2] - f.getbbox()[0] for f in frames]
    if burst:  # 터지는 것: 첫 장이 가장 작고 끝 장이 가장 넓게 퍼진다 (가운데 장은 빛살 때문에 들쭉날쭉해도 된다)
        spread = [max(f.getbbox()[2] - f.getbbox()[0], f.getbbox()[3] - f.getbbox()[1]) for f in frames]
        turning = spread[0] == min(spread) and max(spread) > spread[0] * 2
        loop = frames
    else:
        turning = all(widths[i] > widths[i + 1] for i in range(len(widths) - 1))
        loop = frames + [f.transpose(Image.FLIP_LEFT_RIGHT) for f in frames[-2:0:-1]]
    out = BASE / "icons" / f"{name}_spin"
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("frame_*.png"):
        old.unlink()
    for i, f in enumerate(loop):
        f.save(out / f"frame_{i:02d}.png")
    (out / "spin.json").write_text(json.dumps({"frames": len(loop), "fps": item.get("fps", 12), "drawn": count, "widths": widths, "turning": turning, "loop": not burst},
                                              ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    want = "첫 장이 가장 작고 뒤로 갈수록 크게 퍼짐 (끝 장은 흩어지며 줄어도 된다)" if burst else "너비가 차례로 줄어듦 (도는 것처럼 보임)"
    print(f"{name}: 그린 장 {count} → 트는 장 {len(loop)} · 너비 {widths} · " + (want if turning else "!! 크기가 차례대로 변하지 않는다 — 눈으로 확인"))
    return 0 if turning else 1


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["generate", "process"])
    ap.add_argument("name")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--engine", choices=["codex", "agy"], default=os.environ.get("GEN_IMAGE_ENGINE", "codex"))
    a = ap.parse_args()
    sys.exit(generate(a.name, a.force, a.engine) if a.cmd == "generate" else process(a.name))


if __name__ == "__main__":
    main()
