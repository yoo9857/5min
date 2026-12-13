"""타워 발포 스프라이트 시트(초록 #00FF00 배경 2x2 등 격자) → 기존 frame_00.png 기준 정합 프레임 + JSON 갱신.

  python tools/art/slice_tower_fire.py art/sprites/raw/world/tower_cannon_fire.png art/sprites/tower_cannon

처리:
  1) 4모서리 배경색 기준 외곽 플러드필 크로마키 + 가장자리 2px 초록 번짐 제거 (하단 풀·이끼 보존)
  2) 빈 초록 골짜기를 찾아 rows x cols 격자로 분리 (떨어진 불꽃·파편 보존)
  3) 기존 frame_00.png 의 하단 석조 받침(정지 영역)과 스케일·위치 정합 (흔들림 0)
  4) frame_00.png 는 HUD 아이콘용 원본 그대로 유지하고, frame_01..N.png 는 중심 대칭 폭으로 저장
  5) <name>.json 에 attack 애니메이션 추가, <name>_strip.png 및 art/build/<name>_fire_check.png 검수판 저장
"""
import argparse
import json
import math
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
ROOT = Path(__file__).resolve().parents[2]


def chroma_key_exterior(im: Image.Image) -> Image.Image:
    """외곽 플러드필 + 순수 초록 구멍 제거 + 가장자리만 초록 번짐(JPEG fringe) 제거."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba, dtype=np.float32)
    h, w, _ = arr.shape
    corners = np.array([arr[2, 2, :3], arr[2, w - 3, :3], arr[h - 3, 2, :3], arr[h - 3, w - 3, :3]])
    bg = np.median(corners, axis=0)

    rgb = arr[:, :, :3]
    dist = np.linalg.norm(rgb - bg, axis=2)
    g_excess = rgb[:, :, 1] - np.maximum(rgb[:, :, 0], rgb[:, :, 2])

    # 1차 순수 배경 후보 (풀·이끼는 g_excess ~ 40-71, dist > 140 이므로 걸리지 않음)
    pure_bg = (dist < 62.0) | ((rgb[:, :, 1] > 175.0) & (g_excess > 115.0))
    soft_bg = (dist < 112.0) | ((rgb[:, :, 1] > 140.0) & (g_excess > 82.0))

    # 외곽에서 연결된 배경 플러드필 (8방향으로 좁은 틈새까지 깨끗하게 제거)
    ext = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if pure_bg[y, x] and not ext[y, x]:
                ext[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if pure_bg[y, x] and not ext[y, x]:
                ext[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and not ext[ny, nx] and soft_bg[ny, nx]:
                    ext[ny, nx] = True
                    q.append((ny, nx))

    # 불꽃/연기/성벽 틈새의 닫힌 크로마키 초록 구멍도 포함
    bg_mask = ext | ((dist < 95.0) & (g_excess > 82.0))

    # 배경에서 3px 이내 테두리 계산 (가장자리 반투명화 + JPEG 초록 번짐 제거)
    def dilate1(mask: np.ndarray) -> np.ndarray:
        d = np.zeros_like(mask)
        d[1:, :] |= mask[:-1, :]
        d[:-1, :] |= mask[1:, :]
        d[:, 1:] |= mask[:, :-1]
        d[:, :-1] |= mask[:, 1:]
        return d

    near1 = dilate1(bg_mask) & ~bg_mask
    near2 = dilate1(near1) & ~(bg_mask | near1)
    near3 = dilate1(near2) & ~(bg_mask | near1 | near2)
    edge = near1 | near2 | near3

    out = arr.copy()
    out[bg_mask] = 0.0

    # 경계 1~2px 부드러운 알파 + 배경색 역혼합
    soft_edge = (near1 | near2) & (dist < 145.0)
    k = np.clip((dist - 55.0) / (145.0 - 55.0), 0.0, 1.0)
    k_safe = np.maximum(k, 0.12)
    for c in range(3):
        unmixed = np.clip((out[:, :, c] - (1.0 - k) * bg[c]) / k_safe, 0.0, 255.0)
        out[:, :, c] = np.where(soft_edge, unmixed, out[:, :, c])
    out[:, :, 3] = np.where(soft_edge, np.minimum(out[:, :, 3], k * 255.0), out[:, :, 3])

    # 경계부 JPEG 초록 번짐 억제 (어두운 외곽선·불꽃·연기 테두리의 초록 찌꺼기 제거)
    max_rb = np.maximum(out[:, :, 0], out[:, :, 2])
    despill_mask = edge & (out[:, :, 1] > max_rb + 6.0)
    out[:, :, 1] = np.where(despill_mask, max_rb + 4.0, out[:, :, 1])

    # 거의 투명한 외곽 먼지 정리
    out[out[:, :, 3] < 24.0] = 0.0
    return Image.fromarray(np.clip(np.round(out), 0, 255).astype(np.uint8))


def find_grid_cuts(alpha: np.ndarray, count: int, axis: int) -> list[int]:
    """투명 골짜기를 찾아 count 개 칸의 경계 좌표를 구한다."""
    proj = (alpha > 30).sum(axis=1 - axis)
    size = len(proj)
    cuts = [0]
    for i in range(1, count):
        target = int(round(size * i / count))
        margin = max(16, size // (count * 4))
        lo, hi = max(1, target - margin), min(size - 1, target + margin)
        band = proj[lo:hi]
        zeros = np.where(band == 0)[0]
        if len(zeros) > 0:
            # 가장 긴 연속 0 구간의 정가운데
            splits = np.where(np.diff(zeros) > 1)[0] + 1
            runs = np.split(zeros, splits)
            best = max(runs, key=len)
            cut = lo + int((best[0] + best[-1]) // 2)
        else:
            cut = lo + int(np.argmin(band))
        cuts.append(cut)
    cuts.append(size)
    return cuts


def _extract_features(arr: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """정합용 특징맵: (알파 실루엣 0..1, 알파 가중 휘도 0..1)."""
    a = arr[:, :, 3].astype(np.float32) / 255.0
    lum = (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]).astype(np.float32) / 255.0
    return a, lum * a


def _fft_best_shift(tmpl_a: np.ndarray, tmpl_l: np.ndarray, img_a: np.ndarray, img_l: np.ndarray) -> tuple[float, int, int]:
    """2D FFT 상관으로 템플릿이 img 안에 가장 잘 맞는 (점수, dx, dy) 반환 (img 좌표 = tmpl 좌표 + (dx, dy))."""
    th, tw = tmpl_a.shape
    ih, iw = img_a.shape
    fh = 1 << (ih + th - 1).bit_length()
    fw = 1 << (iw + tw - 1).bit_length()

    # 템플릿 정규화
    ta = tmpl_a - tmpl_a.mean()
    tl = tmpl_l - tmpl_l.mean()
    ia = img_a - img_a.mean()
    il = img_l - img_l.mean()

    corr = (
        np.fft.irfft2(np.fft.rfft2(ia, (fh, fw)) * np.conj(np.fft.rfft2(ta, (fh, fw))), (fh, fw)) * 0.45
        + np.fft.irfft2(np.fft.rfft2(il, (fh, fw)) * np.conj(np.fft.rfft2(tl, (fh, fw))), (fh, fw)) * 0.55
    )
    # 유효 범위(겹치는 위치)만 검색
    max_dy = ih - th // 2
    max_dx = iw - tw // 2
    min_dy = -th // 2
    min_dx = -tw // 2

    best_score = -1e18
    best_dx = 0
    best_dy = 0
    # 원형 시프트 인덱스 정리
    ys = np.arange(min_dy, max_dy + 1)
    xs = np.arange(min_dx, max_dx + 1)
    sub = corr[np.ix_(ys % fh, xs % fw)]
    idx = int(np.argmax(sub))
    ry, rx = divmod(idx, len(xs))
    best_score = float(sub[ry, rx])
    best_dy = int(ys[ry])
    best_dx = int(xs[rx])
    return best_score, best_dx, best_dy


def align_cell_to_ref(cell: Image.Image, ref: Image.Image, base_frac: float = 0.48) -> tuple[Image.Image, dict]:
    """셀의 타워를 원본 frame_00.png 하단 석조 기단과 정확히 스케일·위치 정합.
    반환: (ref 좌표계로 리샘플된 RGBA 이미지, {scale, dx, dy, mae, crop_origin})
    """
    ref_arr = np.array(ref.convert("RGBA"))
    bbox = ref.getbbox()
    if bbox is None:
        sys.exit("!! frame_00.png 가 비어 있습니다")
    rx0, ry0, rx1, ry1 = bbox
    rh = ry1 - ry0
    # 하단 석조 기단·문·방패 영역 (대포 반동·불꽃과 겹치지 않는 정지 부위)
    ty0 = ry1 - int(round(rh * base_frac))
    ty1 = ry1
    tx0, tx1 = max(0, rx0 - 4), min(ref.width, rx1 + 4)
    tmpl = ref_arr[ty0:ty1, tx0:tx1]
    tmpl_a, tmpl_l = _extract_features(tmpl)
    tmpl_mask = tmpl[:, :, 3] > 80

    # 셀의 불투명 영역만 먼저 잘라 탐색
    cb = cell.getbbox()
    if cb is None:
        sys.exit("!! 잘라낸 셀이 비어 있습니다")
    tight = cell.crop(cb)

    # 1단계: 거친 스케일 탐색 (셀 높이/폭 대비 대략 0.70~1.25)
    best = (-1e18, 1.0, 0.0, 0.0)
    for sc in np.linspace(0.72, 1.24, 27):
        sw = max(8, int(round(tight.width * sc)))
        sh = max(8, int(round(tight.height * sc)))
        scaled = np.array(tight.resize((sw, sh), Image.Resampling.BILINEAR))
        ia, il = _extract_features(scaled)
        score, dx, dy = _fft_best_shift(tmpl_a, tmpl_l, ia, il)
        # 에너지 정규화 (스케일이 커질수록 상관이 커지는 편향 방지)
        norm = math.sqrt(float((ia * ia).sum() + (il * il).sum()) + 1e-6)
        nscore = score / max(norm, 1.0)
        if nscore > best[0]:
            best = (nscore, float(sc), float(dx), float(dy))

    _, coarse_sc, coarse_dx, coarse_dy = best
    # tight scaled 좌표 (sx, sy) = tmpl 좌표 (u, v) + (dx, dy)
    # 즉 tight scaled 좌표가 ref 좌표 (tx0 + u, ty0 + v) 에 대응 → ref_x = sx - dx + tx0, ref_y = sy - dy + ty0

    def eval_mae(sc: float, ox: float, oy: float) -> float:
        """ref 좌표계에서 tight 를 (scale=sc, origin=(ox, oy)) 로 배치했을 때 템플릿 영역 L1 오차."""
        # 역변환: tight_pt = (ref_pt - (ox, oy)) / sc
        inv = 1.0 / sc
        # 템플릿 영역만 샘플링 (빠른 평가)
        a_mat = (inv, 0.0, (tx0 - ox) * inv, 0.0, inv, (ty0 - oy) * inv)
        patch = np.array(tight.transform((tx1 - tx0, ty1 - ty0), Image.Transform.AFFINE, a_mat, resample=Image.Resampling.BILINEAR), dtype=np.float32)
        ref_f = tmpl.astype(np.float32)
        union = tmpl_mask | (patch[:, :, 3] > 80)
        if not np.any(union):
            return 1e9
        rgb_err = np.abs(patch[:, :, :3] - ref_f[:, :, :3]).mean(axis=2)
        a_err = np.abs(patch[:, :, 3] - ref_f[:, :, 3])
        return float((rgb_err[union] * 0.65 + a_err[union] * 0.35).mean())

    ox = tx0 - coarse_dx
    oy = ty0 - coarse_dy
    best_mae = eval_mae(coarse_sc, ox, oy)
    best_sc, best_ox, best_oy = coarse_sc, ox, oy

    # 2단계: 세밀 스케일 + 서브픽셀 좌표 최적화 (좌표 하강)
    for sc_step, xy_step in ((0.008, 2.0), (0.003, 0.75), (0.001, 0.25)):
        improved = True
        while improved:
            improved = False
            for dsc in (-sc_step, 0.0, sc_step):
                for dox in (-xy_step, 0.0, xy_step):
                    for doy in (-xy_step, 0.0, xy_step):
                        if dsc == 0.0 and dox == 0.0 and doy == 0.0:
                            continue
                        nsc = best_sc + dsc
                        nox = best_ox + dox
                        noy = best_oy + doy
                        m = eval_mae(nsc, nox, noy)
                        if m < best_mae - 1e-4:
                            best_mae = m
                            best_sc, best_ox, best_oy = nsc, nox, noy
                            improved = True

    # 최종 고품질 리샘플 (tight 전체를 ref 좌표계 기준 bounding box 로 변환)
    new_w = int(math.ceil(tight.width * best_sc)) + 4
    new_h = int(math.ceil(tight.height * best_sc)) + 4
    x_floor = int(math.floor(best_ox)) - 2
    y_floor = int(math.floor(best_oy)) - 2
    inv = 1.0 / best_sc
    mat = (inv, 0.0, (x_floor - best_ox) * inv, 0.0, inv, (y_floor - best_oy) * inv)
    warped = tight.transform((new_w, new_h), Image.Transform.AFFINE, mat, resample=Image.Resampling.BICUBIC)
    info = {
        "scale": round(best_sc, 4),
        "origin": (x_floor, y_floor),
        "exact_origin": (round(best_ox, 2), round(best_oy, 2)),
        "mae": round(best_mae, 2),
        "ref_bbox": (x_floor, y_floor, x_floor + new_w, y_floor + new_h),
    }
    return warped, info


def build_check_board(frames: list[Image.Image], ref_padded: Image.Image, out_path: Path) -> None:
    """검수 이미지: 윗줄 = 어두운 숲바닥 배경 위 전 프레임 / 아랫줄 = frame_00 과 차이(흔들림 검사)."""
    cw, ch = frames[0].size
    n = len(frames)
    board = Image.new("RGBA", (cw * n, ch * 2), (46, 62, 42, 255))
    draw = ImageDraw.Draw(board)
    # 격자선 + 타워 중심선/바닥선 표시
    ref_arr = np.array(ref_padded, dtype=np.float32)
    for i, f in enumerate(frames):
        ox = i * cw
        # 윗줄: 숲색 배경 위에 프레임 올리기
        bg = Image.new("RGBA", (cw, ch), (58, 78, 52, 255))
        bg.alpha_composite(f)
        board.paste(bg, (ox, 0))
        draw.line([(ox + cw // 2, 0), (ox + cw // 2, ch * 2)], fill=(255, 255, 0, 70), width=1)
        draw.line([(ox, ch - 6), (ox + cw, ch - 6)], fill=(255, 255, 0, 90), width=1)

        # 아랫줄: frame_00 대비 절대 차이 시각화 (기단이 검은색이면 흔들림 0)
        f_arr = np.array(f, dtype=np.float32)
        diff = np.abs(f_arr[:, :, :3] - ref_arr[:, :, :3]).mean(axis=2)
        adiff = np.abs(f_arr[:, :, 3] - ref_arr[:, :, 3])
        vis = np.zeros((ch, cw, 4), dtype=np.uint8)
        vis[:, :, 0] = np.clip(diff * 2.5 + adiff * 0.8, 0, 255).astype(np.uint8)
        vis[:, :, 1] = np.clip(ref_arr[:, :, 3] * 0.25, 0, 255).astype(np.uint8)
        vis[:, :, 2] = np.clip(adiff * 1.2, 0, 255).astype(np.uint8)
        vis[:, :, 3] = 255
        board.paste(Image.fromarray(vis), (ox, ch))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    board.save(out_path)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet", help="초록 배경 발포 스프라이트 시트 경로")
    ap.add_argument("out_dir", help="기존 frame_00.png 가 있는 타워 스프라이트 폴더")
    ap.add_argument("--rows", type=int, default=2)
    ap.add_argument("--cols", type=int, default=2)
    ap.add_argument("--fps", type=int, default=10)
    ap.add_argument("--durations", default="0.8,1.0,1.1,1.1", help="attack 프레임별 길이 배수 (쉼표)")
    ap.add_argument("--base-frac", type=float, default=0.48, help="정합에 쓸 하단 정지 영역 비율")
    a = ap.parse_args()

    sheet_path = Path(a.sheet)
    out_dir = Path(a.out_dir)
    ref_path = out_dir / "frame_00.png"
    meta_path = out_dir / f"{out_dir.name}.json"
    if not sheet_path.exists():
        sys.exit(f"시트 없음: {sheet_path}")
    if not ref_path.exists():
        sys.exit(f"기준 idle 그림 없음: {ref_path}")

    ref = Image.open(ref_path).convert("RGBA")
    ref_w, ref_h = ref.size
    print(f"기준 {ref_path.name}: {ref_w}x{ref_h}, bbox={ref.getbbox()}")

    keyed = chroma_key_exterior(Image.open(sheet_path))
    alpha = np.array(keyed.getchannel("A"))
    y_cuts = find_grid_cuts(alpha, a.rows, axis=0)
    x_cuts = find_grid_cuts(alpha, a.cols, axis=1)
    print(f"격자 분할: y={y_cuts}, x={x_cuts}")

    warped_list: list[tuple[Image.Image, dict]] = []
    for r in range(a.rows):
        for c in range(a.cols):
            cell = keyed.crop((x_cuts[c], y_cuts[r], x_cuts[c + 1], y_cuts[r + 1]))
            warped, info = align_cell_to_ref(cell, ref, a.base_frac)
            # 리샘플된 알파 기준 실제 bbox 구하기
            wb = warped.getbbox()
            if wb is None:
                sys.exit(f"!! ({r},{c}) 정합 결과 비어 있음")
            ox, oy = info["origin"]
            info["tight_ref_bbox"] = (ox + wb[0], oy + wb[1], ox + wb[2], oy + wb[3])
            warped_list.append((warped, info))
            idx = r * a.cols + c + 1
            print(f"  frame_{idx:02d}: scale={info['scale']}, mae={info['mae']}, ref_bbox={info['tight_ref_bbox']}")

    # 모든 발포 프레임을 담을 중심 대칭 캔버스 크기 결정 (tower center = ref_w / 2)
    center_x = ref_w / 2.0
    min_x = min(info["tight_ref_bbox"][0] for _, info in warped_list)
    max_x = max(info["tight_ref_bbox"][2] for _, info in warped_list)
    min_y = min(info["tight_ref_bbox"][1] for _, info in warped_list)
    max_y = max(info["tight_ref_bbox"][3] for _, info in warped_list)

    half_w = max(center_x - min_x, max_x - center_x, center_x) + 8
    out_w = int(math.ceil(half_w)) * 2
    top_pad = max(0, int(math.ceil(-min_y)) + 6)
    bot_extra = max(0, int(math.ceil(max_y - ref_h)))
    if bot_extra > 0:
        print(f"  [주의] 아래쪽이 {bot_extra}px 넘쳐 클립됨 (원본 바닥선 유지)")
    out_h = ref_h + top_pad
    shift_x = out_w // 2 - ref_w // 2
    print(f"발포 캔버스: {out_w}x{out_h} (ref_h={ref_h}, top_pad={top_pad}, shift_x={shift_x})")

    # 검수·스트립용 패딩된 idle
    ref_padded = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
    ref_padded.paste(ref, (shift_x, top_pad), ref)

    strip_frames = [ref_padded]
    for i, (warped, info) in enumerate(warped_list, start=1):
        canvas = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
        ox, oy = info["origin"]
        canvas.paste(warped, (ox + shift_x, oy + top_pad), warped)
        canvas.save(out_dir / f"frame_{i:02d}.png")
        strip_frames.append(canvas)

    # 가로 스트립 저장 (frame_00..N 한눈에 확인)
    strip = Image.new("RGBA", (out_w * len(strip_frames), out_h), (0, 0, 0, 0))
    for i, f in enumerate(strip_frames):
        strip.paste(f, (i * out_w, 0))
    strip.save(out_dir / f"{out_dir.name}_strip.png")

    # 검수판 저장 (art/build/ — git 제외)
    check_path = ROOT / "art" / "build" / f"{out_dir.name}_fire_check.png"
    build_check_board(strip_frames, ref_padded, check_path)

    # 메타데이터 JSON 갱신
    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {
        "name": out_dir.name, "pivot": "bottom_center", "anims": {"idle": {"frames": [0], "fps": 1, "loop": True}},
    }
    n_fire = len(warped_list)
    durs = [float(x) for x in a.durations.split(",") if x.strip()]
    if len(durs) != n_fire:
        durs = [1.0] * n_fire
    meta["frame_w"] = ref_w
    meta["frame_h"] = out_h
    meta["frame_count"] = 1 + n_fire
    if top_pad > 0:
        meta["pad"] = [0, top_pad]
    else:
        meta.pop("pad", None)
    meta["anims"]["attack"] = {
        "frames": list(range(1, 1 + n_fire)),
        "fps": a.fps,
        "durations": durs,
        "loop": False,
    }
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"저장 완료: {out_dir} (1 idle + {n_fire} attack), 검수판: {check_path}")


if __name__ == "__main__":
    main()
