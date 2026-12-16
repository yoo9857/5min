## 용사 스킬 아이콘: art/skills/<스킬 id>.png (tools/art/gen_skills.py, 린트 skill-art). 그림이 없으면 null → 부르는 쪽은 글자만 보인다.
## 한 번 읽은 그림은 붙들어 둔다: 창을 닫았다 열 때마다 디스크에서 다시 풀지 않게 (docs/PERFORMANCE.md 원칙 5).
## 작게(28~64px) 그리므로 밉맵으로 가져오고, 그리는 쪽은 texture_filter 를 LINEAR_WITH_MIPMAPS 로 (view 가 맞춰 준다).
class_name SkillArt
extends RefCounted

const DIR := "res://art/skills/%s.png"
const SPECIAL_DIR := "res://art/skills/special/"
## 잠긴 스킬 아이콘의 색 (흐리게)
const LOCKED_TINT := Color(0.55, 0.5, 0.48, 0.6)

static var _held: Dictionary = {}
static var _special_meta: Dictionary = {}


static func icon(skill_id: String) -> Texture2D:
	if not _held.has(skill_id):
		var path := DIR % skill_id
		_held[skill_id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _held[skill_id]


## 스킬 아이콘을 보여 줄 TextureRect (비율 유지 · 가운데 · 밉맵). 그림이 없으면 빈 자리
static func view(side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## view 에 스킬 하나를 채운다 (잠겼으면 흐리게)
static func show_in(rect: TextureRect, skill_id: String, unlocked: bool) -> void:
	rect.texture = icon(skill_id)
	rect.self_modulate = Color.WHITE if unlocked else LOCKED_TINT


## 스페셜 스킬 세 겹 (art/skills/special/): { art, frame, glow, hole }. 그림 · 테 · special.json 중 하나라도 없으면 빈 사전
static func special(special_id: String) -> Dictionary:
	if _special_meta.is_empty():
		var got := JsonIO.read(SPECIAL_DIR + "special.json")
		_special_meta = got["data"] if got["data"] is Dictionary else { "specials": {} }
	var info: Dictionary = (_special_meta.get("specials", {}) as Dictionary).get(special_id, {})
	var art := _special_texture(special_id)
	var frame := _special_texture("frame")
	if info.is_empty() or art == null or frame == null:
		return {}
	var hole := float((_special_meta.get("frame", {}) as Dictionary).get("hole", 0.8))
	return { "art": art, "frame": frame, "glow": Color(str(info.get("glow", "#ffffff"))), "hole": hole }


static func _special_texture(name: String) -> Texture2D:
	var key := "special/" + name
	if not _held.has(key):
		var path := SPECIAL_DIR + name + ".png"
		_held[key] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _held[key]


static func clear_cache() -> void:
	_held.clear()
	_special_meta.clear()
