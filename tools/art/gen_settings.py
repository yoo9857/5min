"""설정 책의 삽화와 가이드북의 봉인 (art/ui/settings/prompts.json): 생성 → 크기 맞춰 자르기.

  python tools/art/gen_settings.py generate [이름 …]   # ChatGPT 이미지 생성 (사용자의 한도를 쓴다, 한 장씩) → art/build/settings/<이름>.png
  python tools/art/gen_settings.py parts                # 스위치 · 밀대의 길과 구슬 (있는 염료 조각에서 셈으로, 그림 생성 없음)
  python tools/art/gen_settings.py process [이름 …]    # 자르기 → art/ui/settings/<이름>.jpg (봉인은 배경을 빼서 art/ui/guide/clasp.png)
"""
import json, subprocess, sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "ui" / "settings"
RAW = ROOT / "art" / "build" / "settings"
JPEG = 90


def generate(name: str, spec: dict) -> None:
    ref = ROOT / spec["ref"] if "ref" in spec else RAW / "ref.png"
    subprocess.run([sys.executable, str(ROOT / "tools/art/gen_image.py"), str(RAW / f"{name}.png"), spec["prompt"], "--kind", spec["kind"],
                    "--style", "world", "--aspect", spec["aspect"], "--ref", str(ref)], check=True)


def cover(art: Image.Image, size: list, focus: list) -> Image.Image:
    """size 비율로 focus 를 가운데 두고 잘라 줄인다"""
    k = min(art.width / size[0], art.height / size[1])
    span = (size[0] * k, size[1] * k)
    at = [min(max(whole * f - part / 2, 0), whole - part) for whole, part, f in zip(art.size, span, focus)]
    return art.resize(size, Image.LANCZOS, box=(at[0], at[1], at[0] + span[0], at[1] + span[1]))


def cut_green(art: Image.Image) -> Image.Image:
    """초록 배경을 빼고 여백을 잘라 정사각형 가운데에 놓는다"""
    import numpy as np
    px = np.asarray(art.convert("RGB")).astype(np.float32)
    spill = px[..., 1] - np.maximum(px[..., 0], px[..., 2])
    alpha = np.clip(1.0 - (spill - 24.0) / 90.0, 0.0, 1.0)
    px[..., 1] = np.minimum(px[..., 1], np.maximum(px[..., 0], px[..., 2]) + 6.0)
    # 쨍한 파랑을 책의 남색 물감으로 가라앉힌다 (금은 그대로)
    blue = np.clip((px[..., 2] - np.maximum(px[..., 0], px[..., 1])) / 80.0, 0.0, 1.0)[..., None]
    dyed = px[..., 2:3] / 255.0 * np.array([62.0, 112.0, 168.0]) + 6.0
    px = px * (1.0 - blue * 0.8) + dyed * blue * 0.8
    cut = Image.fromarray(np.dstack([px, alpha * 255.0]).astype(np.uint8))
    cut = cut.crop(cut.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox())
    side = round(max(cut.size) * 1.04)
    seat = Image.new("RGBA", (side, side))
    seat.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    return seat


def process(name: str, spec: dict) -> None:
    art = Image.open(RAW / f"{name}.png")
    out = ROOT / spec.get("out", f"art/ui/settings/{name}." + ("png" if spec["kind"] == "icons" else "jpg"))
    if spec["kind"] == "icons":
        cut_green(art).resize(spec["size"], Image.LANCZOS).save(out, optimize=True)
    else:
        cover(art.convert("RGB"), spec["size"], spec["focus"]).save(out, quality=JPEG)
    print("→", name)


def parts() -> None:
    """붉은 염료 알약(dye_pill)을 책의 남색 물감으로, 그 테두리만 남긴 잉크 선을 꺼진 길로, 전투 창의 푸른 구슬(opt_bead)을 갈색 잉크 테의 금 구슬로"""
    import numpy as np
    from PIL import ImageFilter
    album = ROOT / "art" / "collection" / "album"
    pill = np.asarray(Image.open(album / "dye_pill.png").convert("RGBA")).astype(np.float32)
    # 물감 = 붉은 곳 (금 선은 초록도 높다). 밝기만 살려 남색 물감의 평균 색으로 옮긴다
    navy = np.asarray(Image.open(album / "dye_tab.png").convert("RGBA")).astype(np.float32)
    middle = navy[50:100, 150:390, :3].reshape(-1, 3).mean(0)
    red = np.clip((pill[..., 0] - pill[..., 1] * 1.55) / 60.0, 0.0, 1.0)[..., None]
    light = pill[..., 0:1] / max(1.0, float(pill[60:90, 100:370, 0].mean()))
    blue = pill.copy()
    blue[..., :3] = pill[..., :3] * (1.0 - red) + np.clip(middle * light, 0, 255) * red
    save(blue, "switch_on", (293, 92))
    solid = Image.fromarray(np.pad(pill[..., 3], 12).astype(np.uint8))
    inner = np.asarray(solid.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32)[12:-12, 12:-12] / 255.0
    whole = pill[..., 3] / 255.0
    ink = np.zeros_like(pill)
    ring = np.clip(whole - inner, 0.0, 1.0)
    ink[..., :3] = np.array([139, 98, 56]) * ring[..., None] + np.array([201, 168, 118]) * (1.0 - ring[..., None])
    ink[..., 3] = (ring * 0.95 + inner * 0.38) * 255.0
    save(ink, "switch_off", (293, 92))
    bead = np.asarray(Image.open(ROOT / "art/ui/battle/opt_bead.png").convert("RGBA")).astype(np.float32)
    grey = bead[..., :3].max(-1) / 255.0
    glass = np.clip((bead[..., 2] - bead[..., 0]) / 50.0, 0.0, 1.0)[..., None]
    ramp = np.stack([np.interp(grey, [0.3, 0.62, 0.86, 1.0], stop) for stop in ([150, 214, 246, 255], [88, 148, 200, 246], [28, 56, 104, 208])], -1)
    dark = np.clip((0.36 - grey) / 0.2, 0.0, 1.0)[..., None]
    gold = bead.copy()
    gold[..., :3] = (bead[..., :3] * (1.0 - glass) + ramp * glass) * (1.0 - dark) + np.array([86, 50, 24]) * dark
    save(gold, "knob", (112, 112))


def save(px, name: str, size: tuple) -> None:
    import numpy as np
    Image.fromarray(np.clip(px, 0, 255).astype(np.uint8)).resize(size, Image.LANCZOS).save(OUT / f"{name}.png", optimize=True)
    print("→", name)


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    specs = {k: v for k, v in json.loads((OUT / "prompts.json").read_text(encoding="utf-8")).items() if k[0] != "_"}
    if len(sys.argv) < 2 or sys.argv[1] not in ("generate", "process", "parts"):
        sys.exit(__doc__)
    if sys.argv[1] == "parts":
        return parts()
    for name in sys.argv[2:] or specs:
        (generate if sys.argv[1] == "generate" else process)(name, specs[name])


if __name__ == "__main__":
    main()
