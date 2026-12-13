"""리그 병합 후 방향마다 따로 그린 부위의 색을 대기 원본과 맞춘다.

가장 가까운 색 한 칸만 쓰면, 채도가 높아진 모자가 머리카락으로 분류된다.
부위가 잘 보이는 위치에서 색 이동량을 재고 같은 재질에 부드럽게 적용한다.
원화와 머리 레이어, 알파 및 리그는 그대로 두고 게임용 몸 프레임에만 적용한다.
"""
from pathlib import Path

import numpy as np
from PIL import Image

import hero_spec as H


def _ramp(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def _parts(cls, lab, y, split, broad=False):
    """(이름, 대표색 표본, 보정 가중치). 조명 차이와 외곽선을 보존한다."""
    light, a, b = lab.T
    if cls == "mage":
        # 첫 단계는 모자 윗부분을 넓게 재서 분홍색으로 뜬 원화도 찾아낸다.
        limit = 26 if broad else 13
        plum = (y < 0.30) & (a > 14) & (b < limit) & (light > 24)
        edge = 21 if broad else 13
        cloth = _ramp(a, 8, 21) * (1 - _ramp(b, edge - 4, edge + 6))
        yield "hat", plum, cloth * _ramp(light, 10, 30)
        if broad:
            return
        braid = (y > 0.38) & (y < 0.78) & (a > 29) & (b > 15) & (b < 41) & (light > 35) & (light < 80)
        coral = _ramp(a, 22, 34) * _ramp(b, 8, 19) * (1 - _ramp(b, 39, 50))
        yield "braid", braid, coral * _ramp(light, 18, 36)
    else:
        if not split:
            hair = (y < 0.30) & (a > 10) & (b > 18) & (light > 26) & (light < 74)
            brown = _ramp(a, 6, 13) * _ramp(b, 11, 22) * (1 - _ramp(light, 60, 77))
            yield "hair", hair, brown * (1 - _ramp(y, 0.30, 0.48)) * _ramp(light, 12, 26)
        blue = (b < -3) & (a > -14) & (a < 7) & (light > 25) & (light < 71)
        cape = _ramp(-b, 0, 6) * _ramp(a, -22, -12) * (1 - _ramp(a, 6, 13))
        yield "cape", blue if split else blue & (y > 0.28), cape * _ramp(light, 14, 27)


def _samples(img, height):
    rows, cols = np.nonzero(img[:, :, 3] > 0)
    opaque = img[rows, cols, 3] >= H.OPAQUE
    top = np.flatnonzero(np.bincount(rows[opaque]) >= 8)[0]
    return (rows, cols), opaque, (rows - top) / height, H.to_lab(img[rows, cols, :3])


def lock_body_set(cls: str, meta: dict, out_dir: Path) -> None:
    if cls not in ("mage", "swordsman"):
        return
    height = H.load_spec(cls)["height_px"]
    _, opaque, y, lab = _samples(H.armed(cls, 0), height)
    target = {name: lab[opaque & sample].mean(axis=0) for name, sample, _ in _parts(cls, lab, y, False)}
    full = set(meta.get("keep_head", []))
    # 기본 공격은 대표 머리가 따로 있다. 검사 망토만 몸에서 따로 맞춘다.
    extra = set(meta["anims"]["attack"]["frames"]) if cls == "swordsman" else set()
    for n in sorted(full | extra):
        path = out_dir / f"frame_{n:02d}.png"
        img = np.array(Image.open(path).convert("RGBA"))
        xy, opaque, y, lab = _samples(img, height)
        original = lab.copy()
        # 첫 보정 뒤 경계에 있던 색이 다시 들어오면 잔차만 한 번 더 맞춘다.
        for broad in ([True, False, False] if cls == "mage" else [False, False]):
            for part, sample, weight in _parts(cls, lab, y, n not in full, broad):
                selected = opaque & sample
                if selected.sum() < 300:
                    continue
                diff = target[part] - lab[selected].mean(axis=0)
                if np.linalg.norm(diff) < (10 if broad else 1.5):
                    continue
                lab += weight[:, None] * np.clip(diff, -25, 25)
        changed = np.any(lab != original, axis=1)
        if changed.any():
            img[xy[0][changed], xy[1][changed], :3] = H.to_rgb(lab[changed])
            Image.fromarray(img).save(path)
