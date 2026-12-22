## 부드러운 값 노이즈의 격자: 칸마다 0~1 무작위 값 하나를 담은 작은 텍스처 (바닥 · 물 셰이더의 noise() 가 읽는다).
## 셰이더는 칸 안의 자리를 Hermite 곡선으로 휜 뒤 그래픽 칩의 선형 보간에 맡긴다 → 모서리 네 곳을 해시해 섞던 것과 같은
## 노이즈를 한 번 읽기로 만든다. 갤럭시 S20+ 에서 전투 20 → 28.6fps (docs/PERFORMANCE.md §4).
## 무늬는 SIZE 칸마다 되풀이된다: 가장 고운 노이즈(좌표 × 5.1)로도 월드 50 이 넘어 한 화면에 두 번 들어오지 않는다.
class_name NoiseLattice
extends RefCounted

const SIZE := 256
const SEED := 20261216

static var _texture: ImageTexture


## 처음 한 번 만들어 붙들어 둔다 (전투마다 다시 만들지 않는다). 반정밀 실수라 보간 결과에 띠가 지지 않는다
static func texture() -> ImageTexture:
	if _texture == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED
		var data := PackedFloat32Array()
		data.resize(SIZE * SIZE)
		for i: int in data.size():
			data[i] = rng.randf()
		var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, data.to_byte_array())
		img.convert(Image.FORMAT_RH)
		_texture = ImageTexture.create_from_image(img)
	return _texture
