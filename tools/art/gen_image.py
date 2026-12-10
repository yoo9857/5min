"""ChatGPT 이미지 생성(Codex CLI)으로 아트 1장을 만든다. 기준 이미지(--ref)로 캐릭터·화풍을 통일.

  python tools/art/gen_image.py <out.png> "<내용>" --kind sheet|sprites|key [--ref art/concept/opening_a.png] [--aspect portrait|landscape|square]

  sheet    캐릭터 설정화 (흰 배경, 여러 각도·표정)
  sprites  스프라이트 시트 (순수 초록 #00FF00 배경, 프레임끼리 떨어뜨림) → slice_sprites.py 로 자름
  key      키아트 한 장면
  map      맵 바닥 텍스처 (정수리에서 내려다본 평면, 그림자·원근 없음) — --ref 로 배치도(map_guide.py)를 준다
  tile     지형 재질 (반복해서 깔 바닥 한 종류, 방향·큰 무늬 없음) → make_tileable.py 로 이음새를 없앤다
  ui       게임 UI 부품 한 개 (초록 배경, 정면, 글자 없음, 가운데) → gen_ui.py 가 오려서 9분할 테두리로
  icons    게임 UI 아이콘 시트 (초록 배경, 정면, 칸마다 하나) → slice_sprites.py 로 자름
  decals   바닥에 납작하게 찍을 무늬 시트 (초록 배경, 위에서 내려다봄) → slice_sprites.py 로 자름
  edit     기준 이미지(--ref 첫 장)를 고쳐 그리기: 화풍·구도·크기 그대로, 지시한 것만 바꿈 (초록 배경). 예: 용사 그림에서 무기만 지우기
기록: art/build/gen_log.jsonl (프롬프트·기준이미지·소요시간) — 같은 아트를 다시 만들 때 사용
"""
import argparse, json, os, shutil, subprocess, sys, time
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
CODEX_JS = Path(os.environ.get("APPDATA", "")) / "npm" / "node_modules" / "@openai" / "codex" / "bin" / "codex.js"
GEN_DIR = Path.home() / ".codex" / "generated_images"

STYLE = ("Cute, trendy 3D cartoon render (modern Pixar / kawaii mobile game look), chibi 2-3 heads tall, big expressive eyes, "
         "rounded chunky shapes, soft colours with bright accents, clean readable silhouettes that read at small mobile size.")
KINDS = {
    "sheet": "A clean CHARACTER DESIGN SHEET on a plain white background, evenly lit, no scenery. ",
    "sprites": ("A GAME SPRITE SHEET on a perfectly flat uniform pure green (#00FF00) background: no shadows on the background, "
                "no gradient, no floor, no vignette. Every frame is a separate full-body figure with a wide empty green gap around it; "
                "frames never touch or overlap. All frames same scale, same camera: three-quarter top-down view (game camera from above "
                "at about 45 degrees), facing down-right. "),
    "key": "A complete key-art scene. ",
    "tile": ("A TILEABLE GROUND MATERIAL texture for a game terrain, seen from DIRECTLY ABOVE (orthographic top-down, no perspective, "
             "no horizon). One single surface type filling the whole square evenly: same density everywhere, no single feature bigger "
             "than about one tenth of the image, no paths, no lines, no stripes, no directional pattern, no vignette, no frame, even soft "
             "lighting with no cast shadows, no strong highlight in one corner. "),
    "ui": ("A single GAME UI ELEMENT for a fantasy mobile game, alone on a perfectly flat uniform pure green (#00FF00) background: "
           "no shadow on the background, no gradient. Seen straight from the FRONT (flat, orthographic), perfectly symmetrical left-right, "
           "crisp clean edges, centred and filling about 80 percent of the canvas, with NO text, NO letters, "
           "NO numbers and NO icons inside it (the game writes its own text on top). "),
    "icons": ("A sheet of separate GAME UI ICONS for a mobile game menu on a perfectly flat uniform pure green (#00FF00) background: "
              "no shadows on the background, no gradient. Each icon is a single chunky hand-painted object seen from the FRONT, "
              "with a bold dark outline so it reads on any background, centred in its own cell with a wide empty green gap around it; "
              "icons never touch. Icons are arranged in a neat grid, all the same size. "),
    "decals": ("A sheet of separate GROUND DECALS on a perfectly flat uniform pure green (#00FF00) background: no shadows on the "
               "background, no gradient. Every item is seen from DIRECTLY ABOVE (orthographic top-down), lies flat on the ground, is "
               "roughly round, and has a wide empty green gap around it; items never touch. Items are arranged in a neat grid. "),
    "edit": ("An EDIT of the first attached image on a perfectly flat uniform pure green (#00FF00) background (no shadow on the "
             "background, no gradient, no floor). Keep the same framing, the same camera, the same size and position of the subject, the "
             "same character design, colours, bold outlines and hand-painted rendering, so the result can be laid exactly over the "
             "original. Change ONLY what the SUBJECT asks for. "),
    "map": ("A seamless GROUND TEXTURE for a game map, seen from DIRECTLY ABOVE (orthographic top-down, camera pointing straight "
            "down, no perspective, no horizon, no sky, no tilted view, no cast shadows longer than a few pixels). It is the flat ground "
            "only: it will be laid on a flat plane in a 3D engine, and 3D trees, water and props are placed on top later. "),
}
MAP_STYLE = ("Hand-painted stylized fantasy look matching a cute 3D cartoon mobile game (soft saturated colours, rich small details "
             "like grass tufts, tiny flowers, pebbles, wheel ruts and footprints on dirt roads, moss), crisp and readable when "
             "scaled down. Fill the whole canvas edge to edge, no border, no frame, no vignette.")
REF_MAP = ("The attached image(s) are the LAYOUT REFERENCE: keep every road, river, bridge, clearing and area exactly where it is "
           "and with the same width and shape; only replace the flat colours with detailed painted ground. ")
WORLD_STYLE = ("Hand-painted storybook fantasy game art that belongs in the SAME WORLD as the reference: soft painterly shading with "
               "visible brush texture, natural slightly muted colours like a sunny forest map, bold dark outlines like the stone UI, "
               "chibi proportions, big expressive eyes, readable at small mobile size. NOT a glossy 3D render, not plastic, not Pixar-like, "
               "no shiny specular highlights.")
REF_WORLD = ("The attached image is the WORLD STYLE reference (game map, UI and icons): paint the subject so it looks like it was made "
             "by the same artist for this exact game; do not copy the reference's content or layout. ")
UI_STYLE = ("Hand-painted MEDIEVAL FANTASY game UI art in the style of a storybook castle: painterly textures (carved grey stone, "
            "aged parchment, wrought iron, oak wood, worn gold), bold dark outlines, warm torch-lit colours, slightly worn edges, "
            "chunky shapes that read at small mobile size. Not glossy plastic, not candy, not sci-fi, not neon.")
REF_UI = ("The attached image is the STYLE reference for the whole UI kit: match its materials, painting style, outline thickness, "
          "lighting and colours exactly so the new piece belongs to the same set; do not copy its layout. ")
REF_EDIT = ("The first attached image is the SOURCE to edit (any other attached image is only a style reference): match it exactly "
            "except for the requested change. ")
REF_STYLE = ("The attached image is only a STYLE reference: match its hand-painted rendering, level of detail and scale of "
             "grass blades and pebbles; do not copy its layout. ")
REF = ("The attached image is the OFFICIAL reference: keep exactly the same characters' faces, hair, outfits, colours, proportions and "
       "the same rendering style. Do not redesign them.")
RULES = "No text, no letters, no numbers, no labels, no logos, no watermark. Nothing gross or scary."
SIZES = {"square": "Square 1024x1024.", "landscape": "Landscape 1536x1024.", "portrait": "Portrait 1024x1536."}


def codex_cmd() -> list[str]:
    """Codex CLI 실행 명령: Windows npm 설치(codex.js) → PATH 의 codex (macOS Homebrew · npm 전역)"""
    if CODEX_JS.exists():
        return ["node", str(CODEX_JS)]
    found = shutil.which("codex")
    if found:
        return [found]
    sys.exit(f"Codex CLI 없음: {CODEX_JS} 도 PATH 의 codex 도 없음  (npm i -g @openai/codex)")


def newest_generated(after):
    files = [p for p in GEN_DIR.rglob("*.png") if p.stat().st_mtime >= after - 2] if GEN_DIR.exists() else []
    return max(files, key=lambda p: p.stat().st_mtime) if files else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out"); ap.add_argument("prompt")
    ap.add_argument("--kind", choices=list(KINDS), required=True)
    ap.add_argument("--ref", action="append", default=[])
    ap.add_argument("--aspect", choices=list(SIZES), default="landscape")
    ap.add_argument("--timeout", type=int, default=900)
    ap.add_argument("--style", choices=["default", "world", "char"], default="default",
                    help="world = 맵·UI 와 같은 손그림 세계관 화풍 (--ref 로 tools 가 만든 style_ref_world.png 를 준다). "
                         "char = 같은 화풍, --ref 는 그대로 따라 그릴 캐릭터 그림 (용사 동작 시트)")
    ap.add_argument("--allow-fallback", action="store_true",
                    help="Codex 가 복사에 실패하면 가장 최근 생성 이미지를 대신 쓴다. 병렬 실행 중에는 다른 작업의 그림을 가져올 수 있어 끄는 게 기본")
    a = ap.parse_args()
    codex = codex_cmd()
    refs = [Path(r).resolve() for r in a.ref]
    for r in refs:
        if not r.exists():
            sys.exit(f"기준 이미지 없음: {r}")
    out = Path(a.out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    build = ROOT / "art" / "build"
    (build / "logs").mkdir(parents=True, exist_ok=True)
    rel = os.path.relpath(out, ROOT).replace("\\", "/")
    ground = a.kind in ("map", "tile", "decals")
    if a.kind == "edit":
        if not refs:
            sys.exit(f"--kind {a.kind} 은 원본 그림을 --ref 로 줘야 한다")
        style, ref_text = "", REF_EDIT
    elif a.style in ("world", "char") and a.kind in ("sprites", "sheet", "key"):
        style, ref_text = WORLD_STYLE, ((REF if a.style == "char" else REF_WORLD) if refs else "")
    elif a.kind in ("icons", "ui"):
        style, ref_text = UI_STYLE, (REF_UI if refs else "")
    else:
        style, ref_text = None, None
    if style is None:
        style = MAP_STYLE if ground else STYLE
        ref_text = (REF_MAP if a.kind == "map" else REF_STYLE) if ground else REF
    full = (f"Use your image generation tool to create ONE image and do nothing else: {KINDS[a.kind]}{style} {SIZES[a.aspect]} "
            f"{ref_text if refs else ''} {RULES} SUBJECT: {a.prompt} Then copy the generated PNG to {rel} (use a shell copy command).")
    cmd = codex + ["exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(ROOT)]
    for r in refs:
        cmd += ["--image", str(r)]
    cmd += ["--", full]
    if out.exists():
        out.unlink()
    t0 = time.time()
    with open(build / "logs" / f"{out.stem}.txt", "w", encoding="utf-8", errors="replace") as lf:
        try:
            subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, stdout=lf, stderr=subprocess.STDOUT, timeout=a.timeout)
        except subprocess.TimeoutExpired:
            lf.write("\n[timeout]\n")
    log_text = (build / "logs" / f"{out.stem}.txt").read_text(encoding="utf-8", errors="replace")
    limited = "usage limit" in log_text
    if not out.exists() and not limited and "ERROR:" not in log_text and a.allow_fallback:
        g = newest_generated(t0)
        if g:
            shutil.copy(g, out)
    if limited:
        print("!! ChatGPT 사용 한도 도달 — " + next((l.strip() for l in log_text.splitlines() if "usage limit" in l), ""))
    ok = out.exists()
    with open(build / "gen_log.jsonl", "a", encoding="utf-8") as jf:
        jf.write(json.dumps({"time": time.strftime("%Y-%m-%d %H:%M"), "out": rel, "kind": a.kind, "refs": [str(r) for r in refs],
                             "prompt": a.prompt, "ok": ok, "sec": round(time.time() - t0)}, ensure_ascii=False) + "\n")
    print(("ok   " if ok else "FAIL ") + rel + f"  ({round(time.time() - t0)} s)")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
