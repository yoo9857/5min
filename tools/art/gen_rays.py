"""뽑기 연출의 빛살 그림을 계산으로 만든다 → art/gacha/rays_wide.png · rays_thin.png · spark_dot.png · spark_star.png (흰색 + 투명도, 게임이 색을 입혀 돌린다).

  python tools/art/gen_rays.py

코드로 매 프레임 그린 쐐기는 가장자리가 각지고(층) 투명도가 8비트로 끊겨 돌 때 지글거린다.
→ 크게 그린 뒤 가로세로 방향으로 흐리고, 가운데서 바깥으로 부드럽게 사라지게 하고, 아주 작은 무작위 값(디더링)을 섞어 띠를 없앤다.
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/gacha"
SIZE = 1024
SPECS = {
	"rays_wide": {"count": 12, "width": 0.62, "soft": 0.9, "core": 0.18, "reach": 0.98},
	"rays_thin": {"count": 20, "width": 0.16, "soft": 0.7, "core": 0.1, "reach": 0.9},
}


def make(count: int, width: float, soft: float, core: float, reach: float) -> Image.Image:
	n = SIZE * 2
	y, x = np.mgrid[0:n, 0:n].astype(np.float64)
	x = (x - n / 2 + 0.5) / (n / 2)
	y = (y - n / 2 + 0.5) / (n / 2)
	r = np.hypot(x, y)
	a = np.arctan2(y, x)
	phase = np.cos(a * count)
	half = np.cos(np.pi * width)
	beam = np.clip((phase - half) / (1.0 - half), 0.0, 1.0)
	beam = beam ** (1.0 + soft) * (3 - 2 * beam)
	beam = np.clip(beam, 0.0, 1.0)
	fade = np.clip(1.0 - r / reach, 0.0, 1.0) ** 1.6
	glow = np.exp(-(r / core) ** 2)
	alpha = np.clip(beam * fade * (0.35 + 0.65 * np.exp(-r * 1.4)) + glow * 0.8, 0.0, 1.0)
	rng = np.random.default_rng(7)
	alpha = alpha * 255.0 + rng.uniform(-0.5, 0.5, alpha.shape)
	img = Image.fromarray(np.clip(alpha, 0, 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)
	white = Image.new("L", (SIZE, SIZE), 255)
	return Image.merge("RGBA", (white, white, white, img))


def save_alpha(alpha: np.ndarray, name: str, size: int) -> None:
	rng = np.random.default_rng(11)
	a8 = np.clip(alpha * 255.0 + rng.uniform(-0.5, 0.5, alpha.shape), 0, 255).astype(np.uint8)
	img = Image.fromarray(a8).resize((size, size), Image.LANCZOS)
	white = Image.new("L", (size, size), 255)
	Image.merge("RGBA", (white, white, white, img)).save(OUT / f"{name}.png")
	print(f"{name}: {size}px")


def sparks() -> None:
	"""spark_dot = 부드러운 빛 알갱이 (밝은 심 + 넓은 번짐), spark_star = 네 갈래 반짝임 (가는 빛줄기 둘 + 짧은 대각 둘 + 심)"""
	n = 512
	y, x = np.mgrid[0:n, 0:n].astype(np.float64)
	x = (x - n / 2 + 0.5) / (n / 2)
	y = (y - n / 2 + 0.5) / (n / 2)
	r = np.hypot(x, y)
	edge = np.clip(1.0 - r, 0.0, 1.0) ** 0.5
	dot = np.clip(np.exp(-(r / 0.16) ** 2) + 0.45 * np.exp(-(r / 0.42) ** 2), 0.0, 1.0) * edge
	save_alpha(dot, "spark_dot", 128)

	def streak(u: np.ndarray, v: np.ndarray, length: float, thick: float) -> np.ndarray:
		return np.exp(-np.abs(u) / length) * np.exp(-(v / thick) ** 2)

	d1 = (x + y) / np.sqrt(2.0)
	d2 = (x - y) / np.sqrt(2.0)
	star = streak(x, y, 0.3, 0.022) + streak(y, x, 0.3, 0.022) + 0.55 * (streak(d1, d2, 0.12, 0.02) + streak(d2, d1, 0.12, 0.02))
	star = np.clip(star + np.exp(-(r / 0.07) ** 2) + 0.3 * np.exp(-(r / 0.3) ** 2), 0.0, 1.0) * edge
	save_alpha(star, "spark_star", 256)


def main() -> None:
	sparks()
	for name, spec in SPECS.items():
		make(**spec).save(OUT / f"{name}.png")
		print(f"{name}: {SIZE}px, rays {spec['count']}")


if __name__ == "__main__":
	main()
