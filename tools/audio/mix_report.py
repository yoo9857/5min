"""tools/verify/sound_mix 가 녹음한 게임 소리(Master 버스)를 읽어 겹칠 때 깨지는지 본다.

  python tools/audio/mix_report.py evidence/sound_mix_<시각>/

봉우리(dBFS) · 꽉 찬 표본 수(잘림, 0 이어야) · 단기 음량(0.4초 창) 최고 · 평균 · 폰 대역 음량, 그리고 시간에 따른 음량 그래프(mix.png).
"""
import json, sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
CLIP = 0.999
WINDOW_SEC = 0.4
HOP_SEC = 0.1


def main() -> None:
    folder = Path(sys.argv[1])
    x, rate = sf.read(str(folder / "mix.wav"), always_2d=True)
    import pyloudnorm as pyln
    meter = pyln.Meter(rate, block_size=WINDOW_SEC)
    peak = float(np.abs(x).max())
    clipped = int((np.abs(x) >= CLIP).sum())
    win, hop = int(WINDOW_SEC * rate), int(HOP_SEC * rate)
    short = []
    for s in range(0, max(1, len(x) - win), hop):
        seg = x[s:s + win]
        short.append(meter.integrated_loudness(seg) if np.abs(seg).max() > 1e-4 else -70.0)
    short = np.array(short)
    from scipy.signal import butter, sosfilt
    phone = sosfilt(butter(4, [400, 9000], btype="bandpass", fs=rate, output="sos"), x, axis=0)
    out = {"sec": round(len(x) / rate, 2), "peak_dbfs": round(20 * np.log10(max(peak, 1e-12)), 2), "clipped_samples": clipped,
           "short_term_max_lufs": round(float(short.max()), 1), "short_term_median_lufs": round(float(np.median(short[short > -70])), 1),
           "integrated_lufs": round(float(pyln.Meter(rate).integrated_loudness(x)), 1),
           "phone_integrated_lufs": round(float(pyln.Meter(rate).integrated_loudness(phone)), 1)}
    summary_path = folder / "summary.json"
    if summary_path.exists():
        out["game"] = json.loads(summary_path.read_text(encoding="utf-8"))
    from PIL import Image, ImageDraw
    w, h = 900, 220
    im = Image.new("RGB", (w, h), (20, 22, 30))
    d = ImageDraw.Draw(im)
    for db_line in (-10, -20, -30, -40):
        y = int(h * (-db_line) / 50)
        d.line([(0, y), (w, y)], fill=(60, 60, 70))
        d.text((4, y - 12), f"{db_line} LUFS", fill=(140, 140, 150))
    pts = [(int(i * w / max(1, len(short) - 1)), int(h * min(50, -v) / 50)) for i, v in enumerate(short)]
    d.line(pts, fill=(250, 190, 90), width=2)
    im.save(folder / "mix.png")
    (folder / "mix_report.json").write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps({k: v for k, v in out.items() if k != "game"}, ensure_ascii=False))
    sys.exit(1 if clipped else 0)


if __name__ == "__main__":
    main()
