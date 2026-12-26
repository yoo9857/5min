"""이미지 생성으로 아트 1장을 만든다. 기준 이미지(--ref)로 캐릭터·화풍을 통일.
엔진: codex = ChatGPT (Codex CLI, 기본) / agy = Gemini (Antigravity CLI 의 image-generator, 나노 바나나).
  고르기: --engine agy, 또는 환경 변수 GEN_IMAGE_ENGINE=agy (다른 도구가 이 스크립트를 부를 때도 그대로 먹는다).
  agy 는 그림을 자기 폴더(~/.gemini/antigravity-cli/brain/<대화>/)에 JPEG 로 저장하고 답을 먼저 끝낸다 → 새 그림이 생길 때까지 기다렸다가 PNG 로 옮긴다.
  한 번에 하나씩만 돌린다 (새로 생긴 그림을 시간으로 찾으므로 동시에 돌리면 서로의 그림을 집는다).

  python tools/art/gen_image.py <out.png> "<내용>" --kind sheet|sprites|key [--ref art/concept/opening_a.png] [--aspect portrait|landscape|square]

  sheet    캐릭터 설정화 (흰 배경, 여러 각도·표정)
  sprites  스프라이트 시트 (순수 초록 #00FF00 배경, 프레임끼리 떨어뜨림) → slice_sprites.py 로 자름
  key      키아트 한 장면
  map      맵 바닥 텍스처 (정수리에서 내려다본 평면, 그림자·원근 없음) — --ref 로 배치도(map_guide.py)를 준다
  tile     지형 재질 (반복해서 깔 바닥 한 종류, 방향·큰 무늬 없음) → make_tileable.py 로 이음새를 없앤다
  storymap 챕터 지도 (비스듬히 내려다본 세밀한 손그림 월드맵, 인물 · UI 없음) — --ref 첫 장 = 배치 안내 그림(gen_story.py, 마디 자리를 지킨다), 둘째 장 = 화풍 기준
  ui       게임 UI 부품 한 개 (초록 배경, 정면, 글자 없음, 가운데) → gen_ui.py 가 오려서 9분할 테두리로
  icons    게임 UI 아이콘 시트 (초록 배경, 정면, 칸마다 하나) → slice_sprites.py 로 자름
  decals   바닥에 납작하게 찍을 무늬 시트 (초록 배경, 위에서 내려다봄) → slice_sprites.py 로 자름
  strips   바닥에 길게 깔 띠 (초록 배경, 위에서 내려다봄, 캔버스 왼쪽 끝에서 오른쪽 끝까지 이어지는 가로 띠 몇 줄) → gen_terrain.py 가 이어 붙게 다듬음
  boss     큰 보스 한 마리의 스프라이트 (초록 배경, 한 장에 한 자세 또는 몇 자세) — --ref 첫 장 = 화풍 기준, 둘째 장 = 자세 밑그림(3D 덩어리 렌더), 셋째 장 = 확정된 디자인
  minimap  전투 미니맵 묶음 (위에서 본 작은 손그림 지도 세 장, gen_minimap.py) — --ref 첫 장 = 실제 전장을 찍은 배치 밑그림, 둘째 장 = 화풍 기준
  edit     기준 이미지(--ref 첫 장)를 고쳐 그리기: 화풍·구도·크기 그대로, 지시한 것만 바꿈 (초록 배경). 예: 용사 그림에서 무기만 지우기
기록: art/build/gen_log.jsonl (프롬프트·기준이미지·소요시간) — 같은 아트를 다시 만들 때 사용
"""
import argparse, json, os, shutil, subprocess, sys, time
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]
CODEX_JS = Path(os.environ.get("APPDATA", "")) / "npm" / "node_modules" / "@openai" / "codex" / "bin" / "codex.js"
GEN_DIR = Path.home() / ".codex" / "generated_images"
AGY_EXE = Path(os.environ.get("LOCALAPPDATA", "")) / "agy" / "bin" / "agy.exe"
AGY_BRAIN = Path.home() / ".gemini" / "antigravity-cli" / "brain"
## agy: 그림 파일이 다 써졌다고 보는 조용한 시간(초), 새 그림을 살피는 간격(초)
AGY_SETTLE_SEC = 3.0
AGY_POLL_SEC = 2.0
## agy 가 그리기에 실패했다고 답하면 (서버 용량 부족 503 등) 시간 끝까지 기다리지 않고 이만큼만 더 본다(초)
AGY_FAIL_GRACE_SEC = 20.0
AGY_FAILED = ("Image generation failed", "UNAVAILABLE", "No capacity", "RESOURCE_EXHAUSTED")

STYLE = ("Cute, trendy 3D cartoon render (modern Pixar / kawaii mobile game look), chibi 2-3 heads tall, big expressive eyes, "
         "rounded chunky shapes, soft colours with bright accents, clean readable silhouettes that read at small mobile size.")
KINDS = {
    "sheet": "A clean CHARACTER DESIGN SHEET on a plain white background, evenly lit, no scenery. ",
    "sprites": ("A GAME SPRITE SHEET on a perfectly flat uniform pure green (#00FF00) background: no shadows on the background, "
                "no gradient, no floor, no vignette. Every frame is a separate full-body figure with a wide empty green gap around it; "
                "frames never touch or overlap. All frames same scale, same camera: three-quarter top-down view (game camera from above "
                "at about 45 degrees), facing down-right. "),
    "key": "A complete key-art scene. ",
    "boss": ("GAME BOSS SPRITE art on a perfectly flat uniform pure green (#00FF00) background: no shadows on the background, no "
             "gradient, no floor, no ground shadow, no vignette. Each figure is one complete creature, fully inside the canvas with a wide "
             "empty green margin on every side: no wing tip, horn or tail is cropped. If several figures are asked for they are separate "
             "cels of the SAME creature at the same scale with a wide empty green gap between them; they never touch or overlap. "
             "Camera for every cel: the game camera, looking down from above at about 45 degrees. "),
    "foe": ("GAME MONSTER ANIMATION SHEET on a perfectly flat uniform pure green (#00FF00) background: no shadows on the background, no "
            "gradient, no floor, no ground shadow, no vignette. Every cel is one complete full-body figure of the SAME creature at the same scale, alone in "
            "its own cell with a wide empty green gap all round; cels never touch, overlap or get cropped. Camera for every cel: the game camera, "
            "looking down from above at about 45 degrees. "),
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
    "strips": ("A sheet of long GROUND STRIPS for a game terrain on a perfectly flat uniform pure green (#00FF00) background: no shadows on "
               "the background, no gradient. Every strip is seen from DIRECTLY ABOVE (orthographic top-down, no perspective), lies flat on the "
               "ground and runs in one straight HORIZONTAL band all the way from the LEFT edge of the canvas to the RIGHT edge, with the same "
               "width and the same height position along its whole length, so its left end meets its right end when the picture is repeated "
               "sideways. A wide empty green gap separates the strips; they never touch. The long upper and lower sides of each strip are "
               "ragged and natural, not ruler-straight. "),
    "masonry": ("A sheet of long MASONRY STRIPS for a game on a perfectly flat uniform pure green (#00FF00) background: no shadows on the "
                "background, no gradient. Every strip is flat and orthographic (no perspective), runs in one straight HORIZONTAL band all the way "
                "from the LEFT edge of the canvas to the RIGHT edge with the same height along its whole length, and its left end meets its right "
                "end when the picture is repeated sideways. The long upper and lower sides of each strip are straight, only slightly chipped. A wide "
                "empty green gap separates the strips; they never touch. "),
    "edit": ("An EDIT of the first attached image on a perfectly flat uniform pure green (#00FF00) background (no shadow on the "
             "background, no gradient, no floor). Keep the same framing, the same camera, the same size and position of the subject, the "
             "same character design, colours, bold outlines and hand-painted rendering, so the result can be laid exactly over the "
             "original. Change ONLY what the SUBJECT asks for. "),
    "storymap": ("A richly detailed illustrated FANTASY WORLD MAP for a premium mobile game's chapter-select screen: a hand-painted "
                 "bird's-eye map seen from high above at a slight three-quarter angle, so buildings, trees and rocks show their fronts and "
                 "roofs as tiny chunky miniatures standing on the land. Dense with lovingly painted detail - individual trees, bushes, "
                 "flowers, rocks, fences, little bridges, lily pads, boats - with crisp clean shapes, soft painterly shading, small drop "
                 "shadows under every object, vivid saturated colours, and deep teal-blue water with lighter shallows hugging the "
                 "shorelines. Winding sandy dirt paths link the places. Professional game-illustration polish, readable at phone size. "
                 "It is NOT a photo, NOT a flat top-down tiling texture, NOT a parchment sketch and NOT a game screenshot. No characters, "
                 "no monsters, no UI, no icons, no path markers, no frame, no border: the land and water fill the whole canvas. "),
    "minimap": ("A sheet of upright MINIMAPS for a premium fantasy tower-defence game, each a tiny hand-painted map of one battlefield seen "
                "from directly above. Clean crisp shapes, strong contrast between road and land, soft painterly shading. "),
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
REF_STORYMAP = ("The FIRST attached image is the LAYOUT GUIDE (a rough diagram, not a style reference): every white circle marks the "
                "exact place of one landmark clearing, and the grey line shows the dirt path that links them in order from the bottom to "
                "the top. Keep every clearing and the path exactly where the guide shows them, but do NOT draw the white circles, the grey "
                "line or the flat guide colours themselves - paint the real map there instead. If a SECOND image is attached it is the "
                "ART STYLE reference: match its camera angle, level of detail, rendering, colour richness and the way water, shores, paths "
                "and miniature buildings are painted, as if the same artist made this map for the same game - but do NOT copy its "
                "layout, its islands or any of its buildings; the content must be the new one described in the SUBJECT. ")
BOSS_STYLE = ("Drawn by the SAME ARTIST as the stone golem and the orc in the style reference, in exactly their style: thick, even, dark "
              "brown-black outline around every shape, chunky simplified forms built from a few big clear pieces, flat cel shading with "
              "only two or three tones per colour and a little soft painterly texture, warm saturated but natural colours, small glowing "
              "accents like the golem's runes. Same amount of detail as the golem - big readable shapes, NOT hundreds of tiny scales, no "
              "fine realistic rendering, no heavy black shadows, no lava cracks all over. But this is the END BOSS, so its character is "
              "fierce and dangerous like the angry orc: sharp angry eyes, bared fangs, big claws and horns, a powerful stance - not cute, "
              "not a baby, not chubby, no friendly face. A flat 2D cartoon painting: NOT a 3D render, not low-poly, no plastic gloss.")
FOE_STYLE = BOSS_STYLE.split("But this is the END BOSS")[0] + ("It is an ordinary monster of a storybook adventure for children: a clear funny-fierce "
             "character, chibi proportions about two and a half heads tall, never gory. A flat 2D cartoon painting: NOT a 3D render, no plastic gloss.")
REF_FOE = ("The attached image is the ART STYLE reference (monsters of this exact game): match its outline weight, cel shading, level of detail and "
           "colour richness as if the same artist painted the new creature; do not copy its content. ")
REF_BOSS = ("The FIRST attached image is the ART STYLE reference (monsters and scenery of this exact game): match its outline weight, "
            "cel shading, level of detail and colour richness as if the same artist painted the new creature; do not copy its content. "
            "If a SECOND image is attached it is a rough 3D BLOCKOUT used only as a POSE AND VIEW GUIDE: keep its pose, viewing angle, "
            "facing direction, limb and wing placement and overall proportions, but repaint everything from scratch as rich 2D art - do "
            "not keep its flat polygons, its grey background or its stiff shapes. If a THIRD image is attached it is the APPROVED "
            "DESIGN of the creature: keep exactly the same creature (colours, horns, face, scales, markings, proportions). ")
REF_MINIMAP = ("The FIRST attached image is the exact LAYOUT to repaint: the result is laid over it pixel for pixel, so nothing may move. The SECOND "
               "attached image only shows the painting style of the game's interface and its minimap. ")
REF_EDIT = ("The first attached image is the SOURCE to edit (any other attached image is only a style reference): match it exactly "
            "except for the requested change. ")
REF_STYLE = ("The attached image is only a STYLE reference: match its hand-painted rendering, level of detail and scale of "
             "grass blades and pebbles; do not copy its layout. ")
REF = ("The attached image is the OFFICIAL reference: keep exactly the same characters' faces, hair, outfits, colours, proportions and "
       "the same rendering style. Do not redesign them.")
RULES = "No text, no letters, no numbers, no labels, no logos, no watermark. Nothing gross or scary."
RULES_BOSS = "No text, no letters, no numbers, no labels, no logos, no watermark. Fierce and threatening, but no blood and no gore."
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


def agy_images() -> dict:
    """agy 가 지금까지 만든 그림 파일 → 고친 시각"""
    if not AGY_BRAIN.exists():
        return {}
    # 기준 이미지는 agy 가 .tempmediaStorage · .user_uploaded 에 복사해 둔다 — 그것을 새 그림으로 집으면 생성이 실패해도
    # 기준 이미지가 결과로 저장되고 ok 로 끝난다 (2026-12-19, 한도 초과 때 두 번 그랬다)
    skip = {".system_generated", ".tempmediaStorage", ".user_uploaded"}
    return {p: p.stat().st_mtime for ext in ("*.jpg", "*.jpeg", "*.png", "*.webp") for p in AGY_BRAIN.rglob(ext)
            if not skip.intersection(p.parts)}


def run_agy(full: str, refs: list, out: Path, timeout: int, log) -> None:
    """Antigravity CLI 로 그림 한 장: 답은 먼저 끝나고 그림은 뒤에 생기므로, 새 그림 파일이 생겨 크기가 멈출 때까지 기다렸다가 out 으로 옮긴다."""
    from PIL import Image
    if not AGY_EXE.exists():
        sys.exit(f"Antigravity CLI 없음: {AGY_EXE}  (irm https://antigravity.google/cli/install.ps1 | iex → agy login)")
    before = agy_images()
    ask = ("Use your image-generator subagent to create ONE image and do nothing else. Do not run shell commands, do not write code, "
           "do not ask questions. Pass the brief below to the subagent word for word.")
    if refs:
        ask += (" REFERENCE IMAGES: first look at these image files and give them to the subagent as reference images, in this order: "
                + "; ".join(str(r) for r in refs) + ".")
    ask += " BRIEF: " + full + " When the image exists, reply with only its file path."
    cmd = [str(AGY_EXE), "-p", ask, "--mode", "accept-edits", "--print-timeout", f"{timeout}s"]
    for folder in sorted({str(r.parent) for r in refs}):
        cmd += ["--add-dir", folder]
    t0 = time.time()
    try:
        subprocess.run(cmd, cwd=ROOT, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT, timeout=timeout)
    except subprocess.TimeoutExpired:
        log.write("\n[timeout]\n")
    log.flush()
    said = Path(log.name).read_text(encoding="utf-8", errors="replace")
    failed = any(m in said for m in AGY_FAILED)
    deadline = (time.time() + AGY_FAIL_GRACE_SEC) if failed else (t0 + timeout)
    newest, seen_size, quiet_since = None, -1, 0.0
    while time.time() < deadline:
        fresh = [p for p, m in agy_images().items() if p not in before or m > before[p] + 0.5]
        if fresh:
            pick = max(fresh, key=lambda p: p.stat().st_mtime)
            size = pick.stat().st_size
            if pick != newest or size != seen_size:
                newest, seen_size, quiet_since = pick, size, time.time()
            elif size > 0 and time.time() - quiet_since >= AGY_SETTLE_SEC:
                Image.open(pick).convert("RGB").save(out)
                log.write(f"\n[agy] {pick} → {out}\n")
                return
        time.sleep(AGY_POLL_SEC)
    log.write("\n[agy] 새 그림이 생기지 않았다" + (" (agy 가 실패라고 답함 — 잠시 뒤 다시)" if failed else "") + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out"); ap.add_argument("prompt")
    ap.add_argument("--kind", choices=list(KINDS), required=True)
    ap.add_argument("--ref", action="append", default=[])
    ap.add_argument("--aspect", choices=list(SIZES), default="landscape")
    ap.add_argument("--timeout", type=int, default=900)
    ap.add_argument("--engine", choices=["codex", "agy"], default=os.environ.get("GEN_IMAGE_ENGINE", "codex"),
                    help="codex = ChatGPT (Codex CLI) / agy = Gemini (Antigravity CLI). 기본은 환경 변수 GEN_IMAGE_ENGINE, 없으면 codex")
    ap.add_argument("--style", choices=["default", "world", "char"], default="default",
                    help="world = 맵·UI 와 같은 손그림 세계관 화풍 (--ref 로 tools 가 만든 style_ref_world.png 를 준다). "
                         "char = 같은 화풍, --ref 는 그대로 따라 그릴 캐릭터 그림 (용사 동작 시트)")
    ap.add_argument("--backdrop", choices=["green", "magenta"], default="green", help="배경색. 풀 · 꽃 · 잎이 많은 물건은 magenta (초록 배경은 잎의 초록까지 걷어 낸다)")
    ap.add_argument("--allow-fallback", action="store_true",
                    help="Codex 가 복사에 실패하면 가장 최근 생성 이미지를 대신 쓴다. 병렬 실행 중에는 다른 작업의 그림을 가져올 수 있어 끄는 게 기본")
    a = ap.parse_args()
    codex = codex_cmd() if a.engine == "codex" else []
    refs = [Path(r).resolve() for r in a.ref]
    for r in refs:
        if not r.exists():
            sys.exit(f"기준 이미지 없음: {r}")
    out = Path(a.out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    build = ROOT / "art" / "build"
    (build / "logs").mkdir(parents=True, exist_ok=True)
    rel = os.path.relpath(out, ROOT).replace("\\", "/")
    ground = a.kind in ("map", "tile", "decals", "strips", "masonry")
    if a.kind == "edit":
        if not refs:
            sys.exit(f"--kind {a.kind} 은 원본 그림을 --ref 로 줘야 한다")
        style, ref_text = "", REF_EDIT
    elif a.style in ("world", "char") and a.kind in ("sprites", "sheet", "key"):
        style, ref_text = WORLD_STYLE, ((REF if a.style == "char" else REF_WORLD) if refs else "")
    elif a.kind == "storymap":
        style, ref_text = WORLD_STYLE, (REF_STORYMAP if refs else "")
    elif a.kind == "minimap":
        style, ref_text = WORLD_STYLE, (REF_MINIMAP if refs else "")
    elif a.kind == "foe":
        style, ref_text = FOE_STYLE, (REF_FOE if refs else "")
    elif a.kind == "boss":
        style, ref_text = BOSS_STYLE, (REF_BOSS if refs else "")
    elif a.kind in ("icons", "ui"):
        style, ref_text = UI_STYLE, (REF_UI if refs else "")
    else:
        style, ref_text = None, None
    if style is None:
        style = MAP_STYLE if ground else STYLE
        ref_text = (REF_MAP if a.kind == "map" else REF_STYLE) if ground else REF
    brief = f"{KINDS[a.kind]}{style} {SIZES[a.aspect]} {ref_text if refs else ''} {RULES_BOSS if a.kind == 'boss' else RULES} SUBJECT: {a.prompt}"
    if a.backdrop == "magenta":
        brief = brief.replace("pure green (#00FF00)", "pure magenta (#FF00FF)").replace("empty green", "empty magenta")
    full = (f"Use your image generation tool to create ONE image and do nothing else: {brief} "
            f"Then copy the generated PNG to {rel} (use a shell copy command).")
    cmd = codex + ["exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(ROOT)]
    for r in refs:
        cmd += ["--image", str(r)]
    cmd += ["--", full]
    if out.exists():
        out.unlink()
    t0 = time.time()
    with open(build / "logs" / f"{out.stem}.txt", "w", encoding="utf-8", errors="replace") as lf:
        if a.engine == "agy":
            run_agy(brief, refs, out, a.timeout, lf)
        else:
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
    if not ok and a.engine == "agy":
        why = next((l.strip() for l in log_text.splitlines() if any(m in l for m in AGY_FAILED)), "")
        if why:
            print("!! agy 실패 — " + why[:200])
    with open(build / "gen_log.jsonl", "a", encoding="utf-8") as jf:
        jf.write(json.dumps({"time": time.strftime("%Y-%m-%d %H:%M"), "out": rel, "kind": a.kind, "refs": [str(r) for r in refs],
                             "prompt": a.prompt, "ok": ok, "sec": round(time.time() - t0), "engine": a.engine}, ensure_ascii=False) + "\n")
    print(("ok   " if ok else "FAIL ") + rel + f"  ({round(time.time() - t0)} s)")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
