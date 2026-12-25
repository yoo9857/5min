"""책 화면(용사 · 무기 · 타워 도감 · 원화 보기 · 로비 탭)의 종이 · 잉크 · 봉인 소리. 새로 만들지 않고, 이미 있는 ElevenLabs 원본에서 쓰지 않던 부분을 잘라 다듬는다 (크레딧 0).

  python tools/audio/cut_book_sfx.py [이름 …]  # art/audio/raw/eleven → art/audio/sfx/<이름>.wav (<이름>_2.wav …)

예: 뽑기 카드 원본은 "스르륵 → 탁" 인데 게임은 끝의 "탁" 만 쓴다 → 앞의 스르륵까지 통째로 쓰면 책장 넘김이다.
크기는 data/config/sfx.json 의 volume_db 가 정한다 (파일은 모두 FILE_LUFS). 고친 뒤 python tools/audio/sfx_audit.py 로 검사.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_sfx_eleven as studio  # noqa: E402

RATE = studio.RATE
FILE_LUFS = -19.0
# 이름 → 후보들. 후보 = 겹칠 조각들: (원본, 시작 초, 끝 초, 차오름 초, 잦아듦 초, 크기 dB, 고음 자르기 Hz, 고르기 0..1)
# 고르기 = 작은 부분을 키워 스르륵과 탁의 차이를 줄이는 정도 (폰에서 스르륵이 묻히지 않게)
BOOK = {
    "page_turn": [[("gacha_card_1", 0.050, 0.420, 0.030, 0.090, 0, 9000, 0.55)],
                  [("gacha_card_2", 0.080, 0.420, 0.030, 0.080, 0, 9000, 0.55)],
                  [("gacha_card_3", 0.060, 0.420, 0.030, 0.090, 0, 9000, 0.55)]],
    "page_pick": [[("gacha_card_3", 0.252, 0.370, 0.010, 0.070, 0, 7000, 0.2)],
                  [("gacha_card_1", 0.265, 0.370, 0.010, 0.060, 0, 7000, 0.2)],
                  [("gacha_card_2", 0.240, 0.340, 0.010, 0.060, 0, 7000, 0.2)]],
    "paper_open": [[("gacha_card_1", 0.060, 0.285, 0.012, 0.110, 0, 8000, 0.5)],
                   [("gacha_card_2", 0.080, 0.250, 0.012, 0.090, 0, 8000, 0.5)]],
    "ink_bloom": [[("before_1223/skill_ink_brush_2", 0.130, 0.760, 0.110, 0.420, 0, 3600, 0.3)],
                  [("before_1223/skill_ink_brush_3", 0.170, 0.800, 0.110, 0.420, 0, 3600, 0.3)]],
    "pen_tick": [[("gacha_seal_1", 0.216, 0.285, 0.002, 0.045, 0, 6500, 0.0)],
                 [("gacha_seal_3", 0.246, 0.312, 0.002, 0.045, 0, 6500, 0.0)]],
    "seal_stamp": [[("build_1", 0.000, 0.260, 0.001, 0.180, 0, 2600, 0.0), ("gacha_seal_2", 0.020, 0.340, 0.002, 0.120, -7, 6000, 0.3)],
                   [("build_3", 0.000, 0.260, 0.001, 0.180, 0, 2600, 0.0), ("gacha_seal_3", 0.020, 0.300, 0.002, 0.120, -9, 6000, 0.3)]],
    # 타워 책: 기중기의 도르래가 도는 소리 · 부품이 이음새에 맞물리는 소리 (돌의 묵직함 + 나무망치 + 걸쇠)
    "part_lift": [[("gacha_chain_1", 0.040, 0.400, 0.040, 0.140, 0, 3200, 0.45)],
                  [("gacha_chain_2", 0.040, 0.400, 0.040, 0.140, 0, 3200, 0.45)]],
    "part_join": [[("build_1", 0.000, 0.300, 0.001, 0.200, 0, 3000, 0.0), ("atk_hammer_1", 0.230, 0.520, 0.004, 0.160, -4, 1500, 0.0), ("gacha_seal_1", 0.216, 0.285, 0.002, 0.045, -9, 5200, 0.0)],
                  [("build_3", 0.000, 0.300, 0.001, 0.200, 0, 3000, 0.0), ("atk_hammer_2", 0.200, 0.440, 0.004, 0.140, -4, 1500, 0.0), ("gacha_seal_3", 0.246, 0.312, 0.002, 0.045, -9, 5200, 0.0)],
                  [("build_1", 0.000, 0.300, 0.001, 0.200, 0, 2600, 0.0), ("atk_hammer_3", 0.170, 0.400, 0.004, 0.140, -4, 1500, 0.0), ("gacha_seal_3", 0.246, 0.312, 0.002, 0.045, -10, 5200, 0.0)]],
}


def soften(x: np.ndarray, hz: float) -> np.ndarray:
    from scipy.signal import butter, sosfiltfilt
    return sosfiltfilt(butter(2, hz, btype="lowpass", fs=RATE, output="sos"), x, axis=0)


def even(x: np.ndarray, amount: float) -> np.ndarray:
    if amount <= 0.0:
        return x
    from scipy.ndimage import gaussian_filter1d
    level = gaussian_filter1d(np.abs(x).max(axis=1), 0.012 * RATE) + 1e-4
    return x * ((level.max() / level) ** amount)[:, None]


def piece(name: str, start: float, end: float, rise: float, fall: float, gain: float, top: float, amount: float) -> np.ndarray:
    x = studio.highpass(studio.decode(studio.RAW / f"{name}.wav"))
    x = soften(even(x[int(start * RATE): int(end * RATE)], amount), top)
    up, down = max(1, int(rise * RATE)), min(len(x), int(fall * RATE))
    x[:up] *= (np.sin(np.linspace(0, np.pi / 2, up)) ** 2)[:, None]
    x[-down:] *= (np.cos(np.linspace(0, np.pi / 2, down)) ** 2)[:, None]
    return x / np.abs(x).max() * 10 ** (gain / 20)


def main() -> None:
    wanted = sys.argv[1:] or list(BOOK)
    for name, takes in ((n, BOOK[n]) for n in wanted):
        for n, layers in enumerate(takes, 1):
            parts = [piece(*layer) for layer in layers]
            x = np.zeros((max(map(len, parts)), 2))
            for part in parts:
                x[: len(part)] += part
            x = np.repeat(x.mean(axis=1, keepdims=True), 2, axis=1)
            x *= 10 ** ((FILE_LUFS - studio.loudness(x)) / 20)
            if np.abs(x).max() > studio.PEAK:
                x, _ = studio.limit(x)
            x = studio.clean_end(x)
            out = studio.OUT / f"{name}{'' if n == 1 else f'_{n}'}.wav"
            sf.write(out, x[:, 0], RATE, subtype="PCM_16")
            print(f"{out.name:18s} {len(x) / RATE:.2f}초  {studio.loudness(x):.1f} LUFS")


if __name__ == "__main__":
    main()
