"""잿불룡의 첫 숨 (웅크림 → 들숨 → 불 → 반동). python tools/verify/dragon_reel.py --godot <Godot> [--folder reel_01]

Pillow와 ffmpeg가 필요하다. evidence/boss/<폴더>에 60fps 영상, 0.4배속 공격 영상, 원본 프레임과 검수표를 남긴다.
첫 반동 직후 끝나는 검수용 촬영이다. 세로 HUD와 정산은 기존 boss_shots.tscn으로, 등장 장면(비행 · 착지 · 포효)은 boss_shots 의 intro 로 확인한다.
"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import time

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]


def sheets(out: Path, data: dict) -> None:
    """공격은 자세가 바뀌는 시각 앞뒤를 촘촘히 뽑는다."""
    poses, clips = data["poses"], data["clips"]
    coil, inhale = poses["coil"], poses["inhale"]
    fire, shot, recoil = data["cels"]["breath"], data["impact"], poses["stagger"]
    picks = {
        "attack": [
            coil, coil + 20, poses["recover"], inhale + 16,
            fire - 10, fire + 8, fire + 24, shot - 22,
            shot - 5, shot + 5, shot + 14, recoil - 5,
            recoil, recoil + 11, recoil + 24, poses["expose"] + 6,
        ],
    }
    font = ImageFont.truetype(str(ROOT / "art/fonts/web/Pretendard-ExtraBold.otf"), 17)
    for clip, indices in picks.items():
        canvas = Image.new("RGB", (1932, 1452), "#12192b")
        for slot, n in enumerate(indices):
            with Image.open(out / f"frames/{n:04d}.jpg") as image:
                tile = image.resize((480, 360), Image.Resampling.LANCZOS)
            draw = ImageDraw.Draw(tile)
            draw.rounded_rectangle((9, 9, 67, 36), 6, fill="#12192b")
            draw.text((38, 22), f"{n:04d}", font=font, anchor="mm", fill="#fff1d1")
            canvas.paste(tile, (slot % 4 * 484, slot // 4 * 364))
        canvas.save(out / f"{clip}.jpg", quality=96, subsampling=0)


def encode(out: Path, name: str, fps: int, start: int, end: int) -> None:
    subprocess.run([
        "ffmpeg", "-loglevel", "error", "-nostdin", "-framerate", str(fps), "-start_number", str(start),
        "-i", "frames/%04d.jpg", "-frames:v", str(end - start), "-an", "-c:v", "libx264",
        "-vf", "scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709",
        "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-crf", "15", "-preset", "fast", "-pix_fmt", "yuv420p", "-movflags", "+faststart", name,
    ], cwd=out, check=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--folder", default=time.strftime("reel_%Y%m%d_%H%M%S"))
    args = parser.parse_args()
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", args.folder):
        parser.error("Use letters, numbers, underscores or dashes for the recording folder.")
    out = ROOT / "evidence/boss" / args.folder
    out.mkdir(parents=True)
    profile = out / "profile"
    profile.mkdir()
    env = dict(os.environ, APPDATA=str(profile), XDG_DATA_HOME=str(profile))
    print(out, flush=True)
    with (out / "record.log").open("wb") as log:
        status = subprocess.run([
            args.godot, "--path", ".", "--resolution", "240x160", "--position", "-12000,-12000",
            "--audio-driver", "Dummy", "--disable-vsync", "--fixed-fps", "60", "--quit-after", "3000",
            "res://tools/verify/boss_shots.tscn", "--", args.folder, "swordsman", "1080", "ko", "clear", "reel",
        ], cwd=ROOT, env=env, timeout=600, stdout=log, stderr=subprocess.STDOUT,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    if status.returncode or "ERROR:" in (out / "record.log").read_text(encoding="utf-8", errors="replace"):
        raise RuntimeError(f"Dragon capture failed. See {out / 'record.log'}")
    data = json.loads((out / "summary.json").read_text(encoding="utf-8"))
    if not data["ok"]:
        raise RuntimeError(f"Missing raid poses. See {out / 'summary.json'}")
    print(data, flush=True)
    sheets(out, data)
    encode(out, "attack.mp4", 60, data["clips"]["attack"], data["frames"])
    encode(out, "attack-slow.mp4", 24, data["clips"]["attack"], data["frames"])


if __name__ == "__main__":
    main()
