"""ChatGPT 이미지 생성(Codex CLI)으로 아트 1장을 만든다. 기준 이미지(--ref)로 캐릭터·화풍을 통일.

  python tools/art/gen_image.py <out.png> "<내용>" --kind sheet|sprites|key [--ref art/concept/opening_a.png] [--aspect portrait|landscape|square]

  sheet    캐릭터 설정화 (흰 배경, 여러 각도·표정)
  sprites  스프라이트 시트 (순수 초록 #00FF00 배경, 프레임끼리 떨어뜨림) → slice_sprites.py 로 자름
  key      키아트 한 장면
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
}
REF = ("The attached image is the OFFICIAL reference: keep exactly the same characters' faces, hair, outfits, colours, proportions and "
       "the same rendering style. Do not redesign them.")
RULES = "No text, no letters, no numbers, no labels, no logos, no watermark. Nothing gross or scary."
SIZES = {"square": "Square 1024x1024.", "landscape": "Landscape 1536x1024.", "portrait": "Portrait 1024x1536."}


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
    a = ap.parse_args()
    if not CODEX_JS.exists():
        sys.exit(f"Codex CLI 없음: {CODEX_JS}  (npm i -g @openai/codex)")
    refs = [Path(r).resolve() for r in a.ref]
    for r in refs:
        if not r.exists():
            sys.exit(f"기준 이미지 없음: {r}")
    out = Path(a.out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    build = ROOT / "art" / "build"
    (build / "logs").mkdir(parents=True, exist_ok=True)
    rel = os.path.relpath(out, ROOT).replace("\\", "/")
    full = (f"Use your image generation tool to create ONE image and do nothing else: {KINDS[a.kind]}{STYLE} {SIZES[a.aspect]} "
            f"{REF if refs else ''} {RULES} SUBJECT: {a.prompt} Then copy the generated PNG to {rel} (use a shell copy command).")
    cmd = ["node", str(CODEX_JS), "exec", "--skip-git-repo-check", "-s", "workspace-write", "-C", str(ROOT)]
    for r in refs:
        cmd += ["--image", str(r)]
    cmd += ["--", full]
    if out.exists():
        out.unlink()
    t0 = time.time()
    with open(build / "logs" / f"{out.stem}.txt", "w", encoding="utf-8", errors="replace") as lf:
        try:
            subprocess.run(cmd, cwd=ROOT, stdout=lf, stderr=subprocess.STDOUT, timeout=a.timeout)
        except subprocess.TimeoutExpired:
            lf.write("\n[timeout]\n")
    if not out.exists():
        g = newest_generated(t0)
        if g:
            shutil.copy(g, out)
    ok = out.exists()
    with open(build / "gen_log.jsonl", "a", encoding="utf-8") as jf:
        jf.write(json.dumps({"time": time.strftime("%Y-%m-%d %H:%M"), "out": rel, "kind": a.kind, "refs": [str(r) for r in refs],
                             "prompt": a.prompt, "ok": ok, "sec": round(time.time() - t0)}, ensure_ascii=False) + "\n")
    print(("ok   " if ok else "FAIL ") + rel + f"  ({round(time.time() - t0)} s)")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
