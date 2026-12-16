"""용사 스킬 아이콘 (data/source/skills.csv 의 id 마다 하나). 지시문 · 시트 묶음은 art/skills/prompts.json.

  python tools/art/gen_skills.py generate --engine agy          # raw/<시트>.png 가 없는 시트만 생성 (한 번에 한 장씩)
  python tools/art/gen_skills.py generate --only arcane --force # 그 시트만 다시
  python tools/art/gen_skills.py rim --only warrior arcane      # 메달 테두리만 첫 시트에 맞춰 다시 그림 (그림은 그대로)
  python tools/art/gen_skills.py process                        # raw/<시트>.png → art/skills/<id>.png + art/build/skills_preview.png
  python tools/art/gen_skills.py preview                        # 미리보기만 다시 (게임 크기 · 양피지와 어두운 판 위)
  python tools/art/gen_skills.py special-generate --engine agy  # 스페셜 스킬: 전설 테 + 스킬마다 꽉 찬 그림 (art/skills/special/prompts.json)
  python tools/art/gen_skills.py special-process                # → art/skills/special/{frame,<id>}.png + special.json (테 구멍 크기 · 빛 색)

시트 한 장 = 동그란 메달 6개 (3칸 × 2줄, 초록 배경). 메달마다 바탕 원의 색이 속성이다 (prompts.json 의 skills 설명 끝).
오리기: 가장자리와 이어진 초록만 배경으로 지운다 (메달 안의 초록 · 청록은 남는다) → 덩어리 6개를 줄 우선 순서로.
덩어리가 6개보다 많거나 적으면 (7번째 덩어리가 6번째의 MAX_EXTRA 배 넘게 크면) 잘못 그린 시트로 보고 멈춘다.
"""
import argparse, json, subprocess, sys, time
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
DIR = ROOT / "art/skills"
RAW = DIR / "raw"
PREVIEW = ROOT / "art/build/skills_preview.png"
sys.path.insert(0, str(Path(__file__).parent))
from gen_ui import despill_edge  # noqa: E402

ROWS = 2
## 그리기에 실패하면 (서버 용량 부족 등) 이만큼 기다렸다 다시 (초, 횟수 = 길이)
RETRY_WAIT_SEC = [60, 180, 420]
## 이 말이 나오면 기다려도 소용없다 (하루 · 몇 시간 단위 사용 한도) → 다시 하지 않고 멈춘다
QUOTA = ("사용 한도", "quota", "RESOURCE_EXHAUSTED", "exhausted your capacity")
## 배경색과의 거리: 이 안이면 완전 투명, KEY_SOFT 까지는 반투명 가장자리 (slice_sprites 와 같은 값)
KEY_CLEAR = 45
KEY_SOFT = 95
## 메달이 아닌 덩어리(반짝이 조각)로 보는 크기: 가장 작은 메달 넓이의 이 비율 이하
MAX_EXTRA = 0.2
## 아이콘 가장자리 여백 (px)
PAD = 6
## 미리보기: 게임에서 보이는 크기와 판 색 (양피지 = 캐릭터 화면, 어두운 판 = 전투 HUD)
PREVIEW_SIZES = (96, 48)
PREVIEW_BACKS = ((233, 217, 176), (34, 38, 52))


def spec() -> dict:
    return json.loads((DIR / "prompts.json").read_text(encoding="utf-8"))


def csv_ids() -> list[str]:
    rows = (ROOT / "data/source/skills.csv").read_text(encoding="utf-8-sig").splitlines()
    return [r.split(",", 1)[0] for r in rows[1:] if r and not r.startswith("#")]


def sheet_prompt(s: dict, sheet: dict) -> str:
    items = " ".join(f"{i + 1}) {s['skills'][sid]}." for i, sid in enumerate(sheet["ids"]))
    return (f"Exactly {len(sheet['ids'])} skill icons in {ROWS} rows of {len(sheet['ids']) // ROWS}, in this order "
            f"(left to right, top row first): {items} {s['emblem']}")


def generate(only: set, force: bool, engine: str) -> int:
    s = spec()
    RAW.mkdir(parents=True, exist_ok=True)
    ref = ROOT / s["style_ref"]
    todo = [sh for sh in s["sheets"] if (not only or sh["name"] in only) and (force or not (RAW / f"{sh['name']}.png").exists())]
    print(f"생성 {len(todo)}장: {' '.join(sh['name'] for sh in todo)}")
    failed = []
    for sh in todo:
        args = [str(RAW / f"{sh['name']}.png"), sheet_prompt(s, sh), "--kind", "icons", "--aspect", "landscape", "--engine", engine,
                "--ref", str(ref)]
        if not run_image(args, sh["name"]):
            failed.append(sh["name"])
    return 1 if failed else 0


def run_image(args: list, label: str) -> bool:
    """gen_image.py 한 번. 실패하면 (서버 용량 부족 등) RETRY_WAIT_SEC 만큼 기다렸다 다시, 사용 한도면 바로 멈춤."""
    for attempt, wait in enumerate(RETRY_WAIT_SEC + [None], 1):
        r = subprocess.run([sys.executable, str(ROOT / "tools/art/gen_image.py")] + args,
                           cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace")
        said = (r.stdout + r.stderr).strip().splitlines()
        print(f"[{label} {attempt}번째] " + " / ".join([l for l in said if l.startswith("!!")] + said[-1:]), flush=True)
        if r.returncode == 0 or wait is None or any(q in l for l in said for q in QUOTA):
            return r.returncode == 0
        print(f"  {wait}초 뒤 다시", flush=True)
        time.sleep(wait)
    return False


def rim(names: list, engine: str) -> int:
    """시트마다 메달 테두리가 조금씩 다르게 나오면, 첫 시트(prompts.json sheets[0])의 테두리로 맞춰 다시 그린다 (그림 · 바탕색은 그대로).
    고치기 전 시트는 art/build/skills_before/ 에 남긴다 → 나빠졌으면 되돌린다."""
    s = spec()
    base = RAW / f"{s['sheets'][0]['name']}.png"
    keep = ROOT / "art/build/skills_before"
    keep.mkdir(parents=True, exist_ok=True)
    failed = []
    for name in names:
        src = RAW / f"{name}.png"
        backup = keep / f"{name}.png"
        if not backup.exists():
            backup.write_bytes(src.read_bytes())
        args = [str(src), s["rim_edit"], "--kind", "edit", "--aspect", "landscape", "--engine", engine,
                "--ref", str(backup), "--ref", str(base)]
        if not run_image(args, f"{name} 테두리"):
            failed.append(name)
            if not src.exists():
                src.write_bytes(backup.read_bytes())
    return 1 if failed else 0


def key_border(im: Image.Image) -> Image.Image:
    """가장자리와 이어진, 배경색에 가까운 픽셀만 지운다. 배경색은 네 모서리에서 잰다."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    h, w = a.shape[:2]
    corners = np.array([a[y, x, :3] for x in (2, w - 3) for y in (2, h - 3)])
    bg = np.median(corners, axis=0)
    dist = np.sqrt(((a[:, :, :3] - bg) ** 2).sum(axis=2))
    near = (dist < KEY_SOFT).astype(np.uint8)
    n, labels = cv2.connectedComponents(near, connectivity=4)
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))) - {0}
    outside = np.isin(labels, list(edge)) & (near > 0)
    k = np.clip((dist - KEY_CLEAR) / (KEY_SOFT - KEY_CLEAR), 0.05, 1.0)
    rgb = a[:, :, :3]
    unmixed = np.clip((rgb - (1 - k[:, :, None]) * bg) / k[:, :, None], 0, 255)
    out = a.copy()
    out[:, :, :3] = np.where(outside[:, :, None], unmixed, rgb)
    alpha = np.where(dist < KEY_CLEAR, 0.0, 255.0 * k)
    out[:, :, 3] = np.where(outside, np.minimum(a[:, :, 3], alpha), a[:, :, 3])
    return Image.fromarray(out.astype(np.uint8))


def medals(im: Image.Image, count: int) -> list[Image.Image]:
    """덩어리 count 개를 줄 우선(왼→오) 순서로. 작은 조각은 가장 가까운 메달에 합친다. 개수가 다르면 ValueError."""
    solid = (np.asarray(im.getchannel("A")) > 40).astype(np.uint8)
    n, _, stats, centers = cv2.connectedComponentsWithStats(solid, connectivity=8)
    blobs = sorted(range(1, n), key=lambda i: -stats[i, cv2.CC_STAT_AREA])
    if len(blobs) < count:
        raise ValueError(f"메달 {count}개를 기대했는데 {len(blobs)}개")
    main = blobs[:count]
    smallest = stats[main[-1], cv2.CC_STAT_AREA]
    if len(blobs) > count and stats[blobs[count], cv2.CC_STAT_AREA] > smallest * MAX_EXTRA:
        raise ValueError(f"메달 {count}개보다 많다 ({count + 1}번째 덩어리 넓이 {stats[blobs[count], cv2.CC_STAT_AREA]} / 가장 작은 메달 {smallest})")
    boxes = {i: [stats[i, 0], stats[i, 1], stats[i, 0] + stats[i, 2], stats[i, 1] + stats[i, 3]] for i in main}
    for b in blobs[count:]:
        m = min(main, key=lambda i: float(((centers[i] - centers[b]) ** 2).sum()))
        bx = [stats[b, 0], stats[b, 1], stats[b, 0] + stats[b, 2], stats[b, 1] + stats[b, 3]]
        boxes[m] = [min(boxes[m][0], bx[0]), min(boxes[m][1], bx[1]), max(boxes[m][2], bx[2]), max(boxes[m][3], bx[3])]
    row_h = im.height / ROWS
    order = sorted(main, key=lambda i: (int(centers[i][1] // row_h), centers[i][0]))
    return [im.crop(tuple(int(v) for v in boxes[i])) for i in order]


def square(im: Image.Image, size: int) -> Image.Image:
    im = im.crop(im.getbbox())
    k = (size - PAD * 2) / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return canvas


def process(only: set) -> int:
    s = spec()
    bad = []
    for sh in s["sheets"]:
        if only and sh["name"] not in only:
            continue
        src = RAW / f"{sh['name']}.png"
        if not src.exists():
            print(f"원본 없음: {src.relative_to(ROOT).as_posix()}")
            bad.append(sh["name"])
            continue
        try:
            cut = medals(despill_edge(key_border(Image.open(src))), len(sh["ids"]))
        except ValueError as e:
            print(f"FAIL {sh['name']}: {e}")
            bad.append(sh["name"])
            continue
        for sid, im in zip(sh["ids"], cut):
            square(im, int(s["size"])).save(DIR / f"{sid}.png")
            mipmapped(DIR / f"{sid}.png")
        print(f"ok   {sh['name']}: {' '.join(sh['ids'])}")
    preview()
    print("게임에 넣기: godot --headless --path . --import")
    return 1 if bad else 0


def mipmapped(png: Path) -> None:
    """작게 그리는 아이콘이라 밉맵으로 가져오게 .import 를 맞춘다 (없으면 설정만 담아 만들고, Godot 이 --import 때 나머지를 채운다)."""
    imp = Path(str(png) + ".import")
    if not imp.exists():
        imp.write_bytes(b'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\nmipmaps/generate=true\n')
        return
    text = imp.read_bytes().decode("utf-8")
    if "mipmaps/generate=true" not in text:
        imp.write_bytes(text.replace("mipmaps/generate=false", "mipmaps/generate=true").encode("utf-8"))


def preview() -> None:
    s = spec()
    ids = [sid for sh in s["sheets"] for sid in sh["ids"]]
    cell = sum(PREVIEW_SIZES) + 24
    cols = 6
    rows = (len(ids) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell * len(PREVIEW_BACKS), rows * (max(PREVIEW_SIZES) + 30)), (128, 128, 128, 255))
    draw = ImageDraw.Draw(sheet)
    for n, sid in enumerate(ids):
        path = DIR / f"{sid}.png"
        if not path.exists():
            continue
        icon = Image.open(path).convert("RGBA")
        r, c = divmod(n, cols)
        for bi, back in enumerate(PREVIEW_BACKS):
            x0 = (bi * cols + c) * cell
            y0 = r * (max(PREVIEW_SIZES) + 30)
            draw.rectangle([x0, y0, x0 + cell - 1, y0 + max(PREVIEW_SIZES) + 29], fill=back + (255,))
            x = x0 + 8
            for px in PREVIEW_SIZES:
                sheet.alpha_composite(icon.resize((px, px), Image.LANCZOS), (x, y0 + 4 + (max(PREVIEW_SIZES) - px) // 2))
                x += px + 8
            draw.text((x0 + 8, y0 + max(PREVIEW_SIZES) + 10), sid, fill=(20, 20, 20) if bi == 0 else (230, 230, 230))
    PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PREVIEW)
    print(f"미리보기 → {PREVIEW.relative_to(ROOT).as_posix()}")


## 스페셜 스킬 (art/skills/special/prompts.json): 전설 테 한 장 + 스킬마다 꽉 찬 그림 한 장. 게임(SpecialSkillView)이 그림을 원으로 오리고 테를 얹는다
SPECIAL = DIR / "special"
SPECIAL_SIZE = 512
## 테의 안쪽 구멍 반지름을 잴 때 가운데에서 쏘는 선의 수
HOLE_RAYS = 72
## 전설 테 색 보정 (밝기 · 채도 · 대비): 생성된 금이 어두운 청동빛이라 "전설" 다운 광택으로 끌어올린다
FRAME_GRADE = (1.18, 1.35, 1.12)


def special_spec() -> dict:
    return json.loads((SPECIAL / "prompts.json").read_text(encoding="utf-8"))


def special_generate(only: set, force: bool, engine: str) -> int:
    s = special_spec()
    raw = SPECIAL / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    (raw / ".gdignore").touch()
    jobs = [("frame", [str(raw / "frame.png"), s["frame"], "--kind", "ui", "--aspect", "square", "--engine", engine,
                       "--ref", str(RAW / f"{spec()['sheets'][0]['name']}.png")])]
    for sid, sp in s["specials"].items():
        portrait = ROOT / f"art/sprites/portraits/{sp['hero']}.png"
        jobs.append((sid, [str(raw / f"{sid}.png"), sp["prompt"] + " " + s["art_rules"], "--kind", "key", "--style", "world",
                           "--aspect", "square", "--engine", engine, "--ref", str(portrait)]))
    todo = [j for j in jobs if (not only or j[0] in only) and (force or not Path(j[1][0]).exists())]
    print(f"생성 {len(todo)}장: {' '.join(j[0] for j in todo)}")
    failed = [name for name, args in todo if not run_image(args, name)]
    return 1 if failed else 0


def hole_ratio(frame: Image.Image) -> float:
    """테 안쪽 구멍의 반지름 / 그림 반지름: 가운데에서 HOLE_RAYS 방향으로 처음 불투명한 곳까지 거리의 중앙값"""
    a = np.asarray(frame.getchannel("A")) > 128
    h, w = a.shape
    c = np.array([w / 2.0, h / 2.0])
    hits = []
    for k in range(HOLE_RAYS):
        d = np.array([np.cos(2 * np.pi * k / HOLE_RAYS), np.sin(2 * np.pi * k / HOLE_RAYS)])
        for r in range(1, w // 2):
            x, y = (c + d * r).astype(int)
            if a[y, x]:
                hits.append(r)
                break
    return float(np.median(hits)) / (w / 2.0) if hits else 0.0


def special_process() -> int:
    from slice_sprites import chroma_key
    s = special_spec()
    raw = SPECIAL / "raw"
    meta = {"frame": {}, "specials": {}}
    if (raw / "frame.png").exists():
        im = despill_edge(chroma_key(Image.open(raw / "frame.png")))
        rgb = ImageEnhance.Contrast(ImageEnhance.Color(ImageEnhance.Brightness(im.convert("RGB")).enhance(FRAME_GRADE[0])).enhance(FRAME_GRADE[1])).enhance(FRAME_GRADE[2])
        rgb.putalpha(im.getchannel("A"))
        out = square(rgb, SPECIAL_SIZE)
        out.save(SPECIAL / "frame.png")
        mipmapped(SPECIAL / "frame.png")
        meta["frame"] = {"hole": round(hole_ratio(out), 4)}
        print(f"ok   frame (구멍 반지름 {meta['frame']['hole']:.3f})")
    for sid, sp in s["specials"].items():
        src = raw / f"{sid}.png"
        if not src.exists():
            print(f"원본 없음: {sid}")
            continue
        im = Image.open(src).convert("RGBA")
        side = min(im.size)
        im = im.crop(((im.width - side) // 2, (im.height - side) // 2, (im.width + side) // 2, (im.height + side) // 2))
        im.resize((SPECIAL_SIZE, SPECIAL_SIZE), Image.LANCZOS).save(SPECIAL / f"{sid}.png")
        mipmapped(SPECIAL / f"{sid}.png")
        meta["specials"][sid] = {"hero": sp["hero"], "glow": sp["glow"]}
        print(f"ok   {sid}")
    (SPECIAL / "special.json").write_bytes((json.dumps(meta, ensure_ascii=False, indent="\t") + "\n").encode("utf-8"))
    print("게임에 넣기: godot --headless --path . --import")
    return 0


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["generate", "rim", "process", "preview", "check", "special-generate", "special-process"])
    ap.add_argument("--only", nargs="*", default=[])
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--engine", choices=["codex", "agy"], default="agy")
    a = ap.parse_args()
    if a.cmd == "generate":
        sys.exit(generate(set(a.only), a.force, a.engine))
    if a.cmd == "special-generate":
        sys.exit(special_generate(set(a.only), a.force, a.engine))
    if a.cmd == "special-process":
        sys.exit(special_process())
    if a.cmd == "rim":
        sys.exit(rim(a.only, a.engine))
    if a.cmd == "process":
        sys.exit(process(set(a.only)))
    if a.cmd == "preview":
        preview()
        return
    s = spec()
    listed = [sid for sh in s["sheets"] for sid in sh["ids"]]
    missing = sorted(set(csv_ids()) - set(listed))
    extra = sorted(set(listed) - set(csv_ids()))
    print(f"skills.csv {len(csv_ids())}개 · 시트 {len(listed)}개 · 빠짐 {missing} · 남음 {extra}")
    sys.exit(1 if missing or extra else 0)


if __name__ == "__main__":
    main()
