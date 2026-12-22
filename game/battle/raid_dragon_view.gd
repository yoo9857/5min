## 용의 초상 (준비 화면 · 결과 창 · 창 머리). 전투 자세 컷에서 잘라 둔 온몸 그림 두 칸: 서 있는 자세와 역린을 맞은 자세.
## 그림과 자리 값(art/raid/portrait.png · portrait.json)은 tools/art/dragon_portrait.py 가 만든다. 쓰는 화면이 떠 있는 동안만 메모리에 있다.
class_name RaidDragonView
extends RefCounted

const ART := "res://art/raid/portrait.png"
const META := "res://art/raid/portrait.json"

static var _meta := {}


## 초상 한 칸. struck = 역린을 맞은 자세.
static func picture(struck := false) -> AtlasTexture:
	var cell := float(_data().cell)
	var one := AtlasTexture.new()
	one.atlas = load(ART) as Texture2D
	one.region = Rect2(cell if struck else 0.0, 0.0, cell, cell)
	return one


## 발이 놓인 자리 (칸의 0~1).
static func feet() -> Vector2:
	var at: Array = _data().feet
	return Vector2(float(at[0]), float(at[1]))


## 역린의 자리 (칸의 0~1).
static func heart(struck := false) -> Vector2:
	var at: Array = _data().hearts[1 if struck else 0]
	return Vector2(float(at[0]), float(at[1]))


static func _data() -> Dictionary:
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(META))
	return _meta
