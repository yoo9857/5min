"""App Store 스크린샷을 합성한다: 실제 게임 화면 + 오려 낸 용사 + 아래 띠의 두 단 문구. 상위 게임의 틀(첫눈에 읽는 핵심어 · 장마다 다른 색 · 띠에 걸친 인물)을 따른다.

  uv run --with pillow python tools/store/appstore_shots.py ko [장면,장면]     → store/appstore/shots/<언어>/NN_<장면>.png (1320 × 2868)
게임 화면은 먼저 찍어 둔다 (장면마다 쓰는 화면은 아래 SCENES 의 shot, 찍는 법은 docs/APPSTORE.md):
  godot --path . --fixed-fps 30 res://tools/verify/store_shots.tscn -- --lang=ko --iphone [--only=war]
  godot --path . --fixed-fps 60 res://tools/verify/boss_shots.tscn -- iphone_ko swordsman 1560 ko clear iphone
문구: store/appstore/captions.json. 그리는 것은 크롬(화면 없이)이 한다.
"""
import csv, html, json, subprocess, sys, tempfile
from pathlib import Path

import appstore_cut as cut
from PIL import Image

sys.stdout.reconfigure(encoding="utf-8")
ROOT = cut.ROOT
CUT = cut.OUT
OUT = ROOT / "store/appstore/shots"
SIZE = (1320, 2868)
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
FONT = {"ko": "Jua-Regular.ttf", "en-US": "Jua-Regular.ttf", "ja": "MPLUSRounded1c-Bold.ttf", "zh-Hans": "ZCOOLKuaiLe-Regular.ttf", "zh-Hant": "MPLUSRounded1c-Bold.ttf"}
GAME = {"ko": "ko", "en-US": "en", "ja": "ja", "zh-Hans": "zh", "zh-Hant": "zh"}
LOGO = {"ko": "art/app/logo_ko.png", "en-US": "art/app/raw/logo_en.png", "ja": "art/app/raw/logo_ja.png", "zh-Hans": "art/app/raw/logo_zh.png", "zh-Hant": "store/gen/logo_zh_hant.png"}

# 색: 띠 [어두운, 밝은] · 큰 글자 [위, 아래] · 빛
TONES = {
    "gold": (("#3a1206", "#b3410f"), ("#fff6c2", "#ffb81f"), "#ffb03a"), "fire": (("#3d0508", "#c41e12"), ("#fff3b0", "#ff8a1c"), "#ff6a1f"),
    "violet": (("#170a3d", "#5b2bb8"), ("#f7e6ff", "#c78bff"), "#a35cff"), "sky": (("#05234a", "#1573c9"), ("#f0fdff", "#6fe0ff"), "#49c8ff"),
    "leaf": (("#06301f", "#1a8a4a"), ("#fbffd1", "#b6f04a"), "#a8f04d"), "stone": (("#0b2a2e", "#1c7c80"), ("#eafffb", "#5df0dc"), "#3ff0e0"),
    "rose": (("#3a0a2e", "#b3246f"), ("#ffeef8", "#ff8cc6"), "#ff6bb5"), "royal": (("#121c52", "#3556d6"), ("#fff8cf", "#ffd23f"), "#ffd44a"),
}
# 장면: 색 · 게임 화면(파일 이름) · 화면을 당기는 배율과 가운데 올 점(비율) · 띠에 걸칠 인물 [그림, 높이, 왼쪽, 아래, 뒤집기, 기울기] · 더 얹는 것
SCENES = json.loads((ROOT / "store/appstore/scenes.json").read_text(encoding="utf-8"))["scenes"]

CSS = """
@font-face { font-family: Game; src: url("%(font)s"); }
* { margin: 0; padding: 0; box-sizing: border-box; }
html, body { width: 1320px; height: 2868px; overflow: hidden; background: #000; }
.page { position: relative; width: 1320px; height: 2868px; overflow: hidden; font-family: Game; }
.page > * { position: absolute; }
.game { left: 0; top: 0; width: 1320px; height: 2868px; transform-origin: 0 0; filter: saturate(1.14) contrast(1.05); }
.dim { inset: 0; }
.rays { left: 50%%; top: 40%%; width: 3400px; height: 3400px; transform: translate(-50%%, -50%%); mix-blend-mode: screen; }
.shade { left: 0; right: 0; bottom: 0; height: 1300px; background: linear-gradient(to top, %(dark)s 42%%, %(dark)scc 58%%, transparent); }
.band { left: -40px; right: -40px; bottom: -10px; height: 760px; clip-path: polygon(0 122px, 100%% 0, 100%% 100%%, 0 100%%);
	background: linear-gradient(100deg, %(dark)s, %(light)s 62%%, %(dark)s); }
.band::before { content: ""; position: absolute; inset: 0; background: radial-gradient(circle at 74%% 30%%, #ffffff44, transparent 46%%), url("%(ring)s") right -170px top -10px / 900px no-repeat; opacity: .32; }
.edge { left: -40px; right: -40px; bottom: 612px; height: 150px; }
.hero { filter: drop-shadow(0 0 3px #fff) drop-shadow(0 0 5px #fffc) drop-shadow(0 0 34px %(glow)s) drop-shadow(0 26px 22px #000a); }
.pop { filter: drop-shadow(0 0 26px %(glow)s) drop-shadow(0 26px 24px #000b); }
.small { left: 0; right: 0; bottom: 524px; text-align: center; transform: rotate(-2.6deg); }
.small span { display: inline-block; padding: 15px 46px 17px; border-radius: 22px; background: #0c1330f2; border: 5px solid #ffd98a; color: #fff; font-size: 62px; white-space: nowrap; box-shadow: 0 12px 0 #0006; }
.big { left: 0; right: 0; bottom: 62px; height: 440px; transform: rotate(-2.6deg); }
.line { position: absolute; left: 0; right: 0; text-align: center; white-space: nowrap; line-height: 1; }
.line span { position: absolute; left: 0; right: 0; }
.o3 { -webkit-text-stroke: 58px #0a0f26; text-shadow: 0 16px 0 #0a0f26; } .o2 { -webkit-text-stroke: 34px #fff; } .o1 { -webkit-text-stroke: 20px %(dark)s; }
.fill { background: linear-gradient(to bottom, %(top)s 22%%, %(low)s 82%%); -webkit-background-clip: text; color: transparent; }
.o1, .o2, .o3 { color: transparent; stroke-linejoin: round; paint-order: stroke; -webkit-text-stroke-linejoin: round; }
.logo { filter: drop-shadow(0 18px 26px #000c) drop-shadow(0 0 60px #000a); }
.card { border-radius: 40px; overflow: hidden; border: 12px solid #ffd76a; box-shadow: 0 0 0 5px #5a2b08, 0 0 90px 14px %(glow)s, 0 34px 50px #000c; }
.card img { position: absolute; }
.label { padding: 14px 38px 16px; border-radius: 99px; background: #0c1330f0; border: 5px solid #ffd98a; color: #ffeebb; font-size: 56px; white-space: nowrap; box-shadow: 0 10px 24px #000a; }
"""
FIT = """
document.fonts.ready.then(() => {
	for (const box of document.querySelectorAll('.line')) { let size = +box.dataset.size; const probe = box.querySelector('.fill i');
		do { box.style.fontSize = size + 'px'; size -= 4; } while (probe.getBoundingClientRect().width > 1190 && size > 90); }
	const tip = document.querySelector('.small span'); let s = 62; while (tip.getBoundingClientRect().width > 1230 && s > 34) { s -= 2; tip.style.fontSize = s + 'px'; }
	document.title = 'ready';
});
"""


def url(path: Path) -> str:
    return path.resolve().as_uri()


def newest(name: str, lang: str) -> Path:
    """그 이름의 게임 화면 가운데 가장 새것"""
    folders = [ROOT / f"evidence/boss/iphone_{lang}"] if name.startswith("raid/") else sorted((ROOT / "evidence").glob(f"store_{lang}_*"), reverse=True)
    for folder in folders:
        found = folder / (name.removeprefix("raid/") + ".png")
        if found.exists() and Image.open(found).size == SIZE:
            return found
    raise SystemExit(f"{lang} 의 게임 화면 {name} 이 없다 → 먼저 찍는다 (이 파일 머리말)")


def words(key: str, lang: str) -> str:
    """게임 글자 표의 글 (화면에 있는 이름표와 같은 말). 번체는 captions.json 의 labels"""
    own = json.loads((ROOT / "store/appstore/captions.json").read_text(encoding="utf-8")).get(lang, {}).get("labels", {})
    if key in own:
        return own[key]
    column = {"ko": 1, "en": 2, "ja": 3, "zh": 4}[GAME[lang]]
    return next(row[column] for row in csv.reader((ROOT / "data/source/texts.csv").read_text(encoding="utf-8").splitlines()) if row and row[0] == key)


def place(art: dict, lang: str) -> str:
    """얹는 것 하나. at = [왼쪽, 위] 또는 bottom 이 있으면 아래에서"""
    style = f"left:{art['x']}px;" + (f"bottom:{art['bottom']}px;" if "bottom" in art else f"top:{art['y']}px;")
    turn = f"transform:rotate({art.get('turn', 0)}deg)" + (" scaleX(-1)" if art.get("flip") else "") + ";"
    kind = art.get("kind", "hero")
    if kind == "logo":
        return f"<img class='logo' style='{style}width:{art['w']}px;' src='{url(ROOT / LOGO[lang])}'>"
    if kind == "crop":
        src, (x0, y0, x1, y1) = newest(art["shot"], GAME[lang]), art["box"]
        zoom = art["w"] / (x1 - x0)
        shape = f"clip-path:polygon({art['clip']});" if "clip" in art else ""
        return (f"<div class='pop' style='{style}{turn}{art.get('css', '')}'><div style='position:relative;overflow:hidden;{shape}width:{art['w']}px;height:{round((y1 - y0) * zoom)}px'>"
                f"<img src='{url(src)}' style='position:absolute;width:{1320 * zoom}px;left:{-x0 * zoom}px;top:{-y0 * zoom}px'></div></div>")
    if kind == "label":
        return f"<div class='label' style='{style}{turn}'>{html.escape(words(art['key'], lang))}</div>"
    if kind == "card":
        inner = "".join(f"<img src='{url(CUT / (art['art'] + '.png'))}' style='height:{art['h'] * 1.02}px;left:50%;top:9%;transform:translateX(-50%)'>" for _ in (0,))
        return f"<div class='card' style='{style}{turn}width:{art['w']}px;height:{art['h']}px;background:{art['back']}'>{inner}</div>"
    if kind == "svg":
        return f"<svg style='{style}{turn}' width='{art['w']}' height='{art['h']}' viewBox='{art['view']}'>{art['body']}</svg>"
    source = ROOT / art["file"] if "file" in art else CUT / f"{art['art']}.png"
    return f"<img class='{kind}' style='{style}{turn}height:{art['h']}px;{art.get('css', '')}' src='{url(source)}'>"


def page(name: str, lang: str) -> str:
    scene = SCENES[name]
    band, word, glow = TONES[scene["tone"]]
    small, one, two = json.loads((ROOT / "store/appstore/captions.json").read_text(encoding="utf-8"))[lang][name]
    css = CSS % {"font": url(ROOT / "art/fonts" / FONT[lang]), "dark": band[0], "light": band[1], "top": word[0], "low": word[1], "glow": glow, "ring": url(ROOT / "art/gacha/circle.png")}
    zoom, (cx, cy), (tx, ty) = scene["zoom"], scene["look"], scene.get("to", [0.5, 0.42])
    left = min(0, max(SIZE[0] * (1 - zoom), SIZE[0] * (tx - cx * zoom)))
    top = min(0, max(SIZE[1] * (1 - zoom), SIZE[1] * (ty - cy * zoom)))
    parts = [f"<img class='game' style='transform:translate({left:.0f}px,{top:.0f}px) scale({zoom});{scene.get('css', '')}' src='{url(newest(scene['shot'], GAME[lang]))}'>"]
    if "dim" in scene:
        parts.append(f"<div class='dim' style='background:{scene['dim']}'></div>")
    if "rays" in scene:
        parts.append(f"<img class='rays' style='opacity:{scene['rays'][0]};left:{scene['rays'][1]}%;top:{scene['rays'][2]}%' src='{url(ROOT / 'art/gacha/rays_wide.png')}'>")
    parts += [place(a, lang) for a in scene.get("behind", [])]
    parts.append("<div class='shade'></div><div class='band'></div>")
    parts.append("<svg class='edge' viewBox='0 0 1400 150' preserveAspectRatio='none'><defs><linearGradient id='g'><stop offset='0' stop-color='#8a4b10'/><stop offset='.3' stop-color='#ffe9a3'/><stop offset='.55' stop-color='#d98f22'/>"
                 "<stop offset='.8' stop-color='#fff2bf'/><stop offset='1' stop-color='#a8641a'/></linearGradient></defs><path d='M0 124 L1400 2 L1400 24 L0 146Z' fill='url(#g)' stroke='#2a1204' stroke-width='5'/></svg>")
    parts += [place(a, lang) for a in scene.get("front", [])]
    parts.append(f"<div class='small'><span>{html.escape(small)}</span></div><div class='big'>")
    for text, top_px, size in ((one, 0, scene.get("sizes", [200, 236])[0]), (two, 196, scene.get("sizes", [200, 236])[1])):
        layers = "".join(f"<span class='{c}'>{('<i style=font-style:normal>%s</i>' if c == 'fill' else '%s') % html.escape(text)}</span>" for c in ("o3", "o2", "o1", "fill"))
        parts.append(f"<div class='line' data-size='{size}' style='top:{top_px}px'>{layers}</div>")
    parts.append("</div>")
    return f"<!doctype html><meta charset='utf-8'><style>{css}</style><div class='page'>{''.join(parts)}</div><script>{FIT}</script>"


def render(name: str, lang: str, number: int) -> Path:
    target = OUT / lang / f"{number:02d}_{name}.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        source = Path(temp) / "page.html"
        source.write_text(page(name, lang), encoding="utf-8")
        subprocess.run([CHROME, "--headless=new", f"--user-data-dir={temp}/user", "--allow-file-access-from-files", "--hide-scrollbars", "--no-first-run", "--disable-extensions", "--force-device-scale-factor=1",
                        "--force-color-profile=srgb", "--virtual-time-budget=6000", f"--window-size={SIZE[0]},{SIZE[1]}", f"--screenshot={target}", source.as_uri()], check=True, capture_output=True, timeout=120)
    # App Store 는 투명을 받지 않는다
    img = Image.open(target).convert("RGB")
    if img.size != SIZE:
        raise SystemExit(f"{target.name}: {img.size} (바란 크기 {SIZE})")
    img.save(target, optimize=True)
    return target


def main() -> int:
    lang = sys.argv[1] if len(sys.argv) > 1 else "ko"
    picks = sys.argv[2].split(",") if len(sys.argv) > 2 else list(SCENES)
    if not (CUT / "dragon.png").exists():
        cut.run()
    for number, name in enumerate(SCENES, 1):
        if name in picks:
            print(render(name, lang, number).relative_to(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
