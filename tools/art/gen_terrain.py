"""지형 세트(바닥 재질·스탬프·바닥 무늬)를 만든다. 지시문은 art/terrain/<set>/prompts.json.

  python tools/art/gen_terrain.py generate forest            # raw/ 에 없는 원본만 ChatGPT 로 생성 (동시에 --jobs 개)
  python tools/art/gen_terrain.py generate forest --only road plaza --force   # 골라서 다시 생성
  python tools/art/gen_terrain.py process  forest            # raw/ → 게임용 텍스처 (+ .import 설정)

process 가 하는 일
  tiles   이음새 없는 반복 텍스처로: 반 칸 밀어 둔 그림과 '밝은 쪽이 이기는' 방식으로 섞어 겹친 흔적(유령)이 없게.
  stamps  가운데 원만 남기고 가장자리를 부드럽게 투명하게 (광장·여울·동굴처럼 바닥에 한 번 찍는 그림).
  decals  초록 배경 시트를 잘라(slice_sprites.py) 같은 크기 칸의 아틀라스 한 장(decals.png)으로 묶음.
게임은 data/config/terrain/<set>.json 으로 이 파일들을 찾는다.
"""
import argparse, json, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
TILE_SIZE = 1024
STAMP_SIZE = 1024
STAMP_FEATHER = 0.08   # 원 가장자리에서 투명해지는 폭 (반지름 비율)
SEAM_BAND = 0.22
DECAL_FEATHER = 0.4    # 바닥 무늬가 투명해지기 시작하는 곳 (가장자리에서 반지름 비율)       # 이음새 제거 때 원본을 유지하는 가운데 영역의 경계 폭 (그림 비율)

VRAM_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{path}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def write_import(png: Path, template=VRAM_IMPORT):
    """Godot 가는 3D 용 설정(VRAM 압축 + 밉맵)을 처음부터 쓰게. 이미 있으면 uid 를 살린 채 [params] 만 바꾼다."""
    imp = png.with_name(png.name + ".import")
    text = template.format(path=png.relative_to(ROOT).as_posix())
    if imp.exists():
        old = imp.read_text(encoding="utf-8")
        uid = next((l for l in old.splitlines() if l.startswith("uid=")), None)
        if uid:
            text = text.replace('type="CompressedTexture2D"\n', f'type="CompressedTexture2D"\n{uid}\n', 1)
    imp.write_text(text, encoding="utf-8")


def load_set(name):
    base = ROOT / "art/terrain" / name
    return json.loads((base / "prompts.json").read_text(encoding="utf-8")), base


def jobs(spec, base):
    """[(이름, raw 경로, kind, aspect, 지시문)]"""
    raw = base / "raw"
    out = [(k, raw / f"{k}.png", "tile", "square", v) for k, v in spec["tiles"].items()]
    out += [(k, raw / f"{k}.png", "map", "square", v) for k, v in spec.get("stamps", {}).items()]
    if "decals" in spec:
        out.append(("decals", raw / "decals.png", "decals", "landscape", spec["decals"]["prompt"]))
    return out


def generate(name, only, force, n_jobs):
    spec, base = load_set(name)
    todo = [j for j in jobs(spec, base) if (not only or j[0] in only) and (force or not j[1].exists())]
    ref = ROOT / spec["style_ref"] if spec.get("style_ref") else None

    def run(j):
        key, out, kind, aspect, prompt = j
        cmd = [sys.executable, str(ROOT / "tools/art/gen_image.py"), str(out), prompt, "--kind", kind, "--aspect", aspect]
        if ref and ref.exists() and kind != "decals":
            cmd += ["--ref", str(ref)]
        r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
        lines = (r.stdout + r.stderr).strip().splitlines()
        notes = [l for l in lines if l.startswith("!!")]
        return key, r.returncode, [" ".join(notes + lines[-1:])] if lines else [""]

    print(f"생성 {len(todo)}개: {' '.join(j[0] for j in todo)}")
    with ThreadPoolExecutor(n_jobs) as ex:
        results = list(ex.map(run, todo))
    for key, code, last in results:
        print(("ok   " if code == 0 else "FAIL ") + key + "  " + last[0])
    return 0 if all(code == 0 for _, code, _ in results) else 1


def make_tileable(im: Image.Image) -> Image.Image:
    """반 칸 굴린 그림(가장자리가 원본 가운데라 이어짐)을 가장자리 쪽에 깐다. 경계는 밝기+노이즈로 골라 겹침 없이 맞물림."""
    a = np.asarray(im.convert("RGB").resize((TILE_SIZE, TILE_SIZE), Image.LANCZOS), np.float32)
    n = TILE_SIZE
    b = np.roll(a, (n // 2, n // 2), (0, 1))
    t = np.abs(np.linspace(-1, 1, n, dtype=np.float32))
    edge = np.maximum(t[:, None], t[None, :])
    rng = np.random.default_rng(7)
    noise = np.asarray(Image.fromarray((rng.random((n // 32, n // 32)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC),
                       np.float32) / 255
    lum_a, lum_b = a.mean(2) / 255, b.mean(2) / 255
    keep_a = (1 - edge) * 2.4 + (noise - 0.5) * 0.5 + (lum_a - lum_b) * 0.8 - (1 - SEAM_BAND * 2.4) * 0.5
    w = np.clip(keep_a * 6 + 0.5, 0, 1)
    w = np.asarray(Image.fromarray((w * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), np.float32)[..., None] / 255
    w[edge > 0.97] = 0
    return Image.fromarray((a * w + b * (1 - w)).clip(0, 255).astype(np.uint8))


def make_stamp(im: Image.Image) -> Image.Image:
    im = im.convert("RGB").resize((STAMP_SIZE, STAMP_SIZE), Image.LANCZOS)
    n = STAMP_SIZE
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    r = np.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2)
    alpha = np.clip((1 - r) / STAMP_FEATHER, 0, 1)
    out = im.convert("RGBA")
    out.putalpha(Image.fromarray((alpha * 255).astype(np.uint8)))
    return out


def feather(im: Image.Image) -> Image.Image:
    """바닥 무늬 가장자리를 원형으로 서서히 투명하게 → 동그란 스티커가 아니라 바닥에 스민 것처럼"""
    a = np.asarray(im, np.float32)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot((x - w / 2 + 0.5) / (w / 2), (y - h / 2 + 0.5) / (h / 2))
    a[..., 3] *= np.clip((1 - r) / DECAL_FEATHER, 0, 1)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def make_decal_atlas(raw_sheet: Path, base: Path, count: int, cell: int) -> Image.Image:
    sliced = base / "raw" / "decals_sliced"
    subprocess.run([sys.executable, str(ROOT / "tools/art/slice_sprites.py"), str(raw_sheet), str(sliced),
                    "--anims", f"idle:0-{count - 1}", "--despill"], cwd=ROOT, check=True)
    cols = (count + 1) // 2
    atlas = Image.new("RGBA", (cell * cols, cell * 2), (0, 0, 0, 0))
    for i in range(count):
        fr = Image.open(sliced / f"frame_{i:02d}.png").convert("RGBA")
        fr = feather(fr.crop(fr.getbbox()))
        s = (cell - 8) / max(fr.size)
        fr = fr.resize((max(1, round(fr.width * s)), max(1, round(fr.height * s))), Image.LANCZOS)
        atlas.alpha_composite(fr, ((i % cols) * cell + (cell - fr.width) // 2, (i // cols) * cell + (cell - fr.height) // 2))
    return atlas


def process(name):
    spec, base = load_set(name)
    made = []
    for key in spec["tiles"]:
        src = base / "raw" / f"{key}.png"
        if src.exists():
            make_tileable(Image.open(src)).save(base / f"{key}.png")
            made.append(key)
    for key in spec.get("stamps", {}):
        src = base / "raw" / f"{key}.png"
        if src.exists():
            make_stamp(Image.open(src)).save(base / f"{key}.png")
            made.append(key)
    dec = spec.get("decals")
    if dec and (base / "raw" / "decals.png").exists():
        make_decal_atlas(base / "raw" / "decals.png", base, dec["count"], dec["cell"]).save(base / "decals.png")
        made.append("decals")
    for key in made:
        write_import(base / f"{key}.png")
    missing = [j[0] for j in jobs(spec, base) if j[0] not in made]
    print(f"처리 {len(made)}개 → art/terrain/{name}/" + (f"   (원본 없음: {' '.join(missing)})" if missing else ""))
    return 1 if missing else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["generate", "process"])
    ap.add_argument("set")
    ap.add_argument("--only", nargs="*", default=[])
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--jobs", type=int, default=4)
    a = ap.parse_args()
    sys.exit(generate(a.set, set(a.only), a.force, a.jobs) if a.cmd == "generate" else process(a.set))


if __name__ == "__main__":
    main()
