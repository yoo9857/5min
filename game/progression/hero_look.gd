## 용사 겉모습 고르기 (docs/DESIGN_HERO_EQUIP.md 6장): 몸 · 얼굴 · 무기 세 겹을 한 사전으로 — 몸 프레임(body_id),
## 리그(rig.json: 프레임마다 손 자리 · 머리 자리, 대표 머리들), 손에 든 무기 그림 이음점.
## 몸 세트가 없으면 빈 사전 (전투와 미리보기 모두 전신 초상을 사용), 장착 무기 그림이 없으면 그 직업의 기본 무기, 그것도 없으면 맨손.
class_name HeroLook
extends RefCounted
const FACES_PATH := "res://art/sprites/portraits/faces.json"

const TAG := "HeroLook"
const SPRITE_DIR := "res://art/sprites/"
const WEAPON_DIR := "res://art/weapons/"
const WEAPON_META := "res://art/weapons/weapons.json"
const BODY_SUFFIX := "_body"

static var _rigs: Dictionary = {}
static var _held: Dictionary = {}
static var _held_loaded := false


## 그 용사가 그림에서 손에 드는 무기 id: 늘 그 직업의 기본 무기. 장착한 무기(equipped_id)는 능력치만 바꾸고 그림에는 나오지 않는다
## (무기를 바꿀 때마다 용사마다 손 맞춤 그림이 필요하지 않게 — 무기 수가 용사 수와 상관없어진다). 없으면 "".
static func worn(class_id: String, _equipped_id: String) -> String:
	return GameDB.starter_weapon(class_id)


## 무기 그림 이음점 (art/weapons/weapons.json 항목: held, glow, size, grip, tip_y, end_y …). 없으면 빈 사전.
static func held_meta(weapon_id: String) -> Dictionary:
	if not _held_loaded:
		_held_loaded = true
		var data: Variant = JsonIO.read(WEAPON_META)["data"] if FileAccess.file_exists(WEAPON_META) else null
		_held = data if data is Dictionary else {}
	var def: Dictionary = GameDB.weapons.get(weapon_id, {})
	var art := str(def.get("art", ""))
	return _held.get(art if art != "" else weapon_id, {})


## 검사·마법사는 기존 몸 세트와 새 걸음 시트를, 나머지는 직업별 전신 방향 시트를 쓴다.
static func body_id(class_id: String) -> String:
	return class_id + BODY_SUFFIX if class_id in ["swordsman", "mage"] else "portrait_motion/" + class_id


## 손 리그와 프레임별 보정. 없으면 빈 사전.
static func rig(class_id: String) -> Dictionary:
	if _rigs.has(class_id):
		return _rigs[class_id]
	var dir := SPRITE_DIR + body_id(class_id) + "/"
	var base: Variant = JsonIO.read(dir + "rig.json")["data"] if FileAccess.file_exists(dir + "rig.json") else null
	var out: Dictionary = (base as Dictionary).duplicate(true) if base is Dictionary else {}
	var fix: Variant = JsonIO.read(dir + "rig_fix.json")["data"] if FileAccess.file_exists(dir + "rig_fix.json") else null
	if fix is Dictionary and not out.is_empty():
		var f: Dictionary = fix
		if f.has("fist"):
			out["fist"] = f["fist"]
		var frames: Dictionary = out.get("frames", {})
		var fix_frames: Dictionary = f.get("frames", {})
		for k: String in fix_frames:
			var entry: Dictionary = frames.get(k, {})
			entry.merge(fix_frames[k], true)
			frames[k] = entry
		out["frames"] = frames
	if not out.is_empty() and FileAccess.file_exists(dir + "stride.json"):
		var data := SpriteVisual.frames_of(body_id(class_id))
		(out["frames"] as Dictionary).merge(data.get("stride_poses", {}), true)
		out["arm"] = data.get("arm", {})
		if bool(data.get("drawn_arms", false)):
			out["drawn_arms"] = true
			out["fingers"] = data["fingers"]
	_rigs[class_id] = out
	return out


## 그릴 것: { body: 스프라이트 id, dir: 몸 폴더, rig, weapon_id, held, weapon(무기 정의), type(종류 정의) }. 몸 세트가 없으면 빈 사전
static func resolve(class_id: String, equipped_id: String) -> Dictionary:
	var r := rig(class_id)
	var body := body_id(class_id)
	if r.is_empty() or SpriteVisual.frames_of(body).is_empty():
		if portrait(class_id) == null:
			GameLog.warn_once("look-body:" + class_id, TAG, "'%s' 몸 세트와 초상 없음 → 도형 (tools/art/rig_heroes.py)" % class_id)
		return {}
	var wid := worn(class_id, equipped_id)
	var held: Dictionary = r["held"] if r.has("held") else held_meta(wid)
	if held.is_empty() or held_texture(held) == null:
		GameLog.warn_once("look-held:" + wid, TAG, "무기 '%s' 그림 없음 → 기본 무기 (tools/art/gen_weapons.py)" % wid)
		wid = GameDB.starter_weapon(class_id)
		held = {} if r.has("held") else held_meta(wid)
	if held.is_empty() or held_texture(held) == null:
		GameLog.warn_once("look-starter:" + class_id, TAG, "'%s' 기본 무기 그림도 없음 → 맨손" % class_id)
		held = {}
	var weapon: Dictionary = GameDB.weapons.get(wid, {})
	return { "body": body, "dir": SPRITE_DIR + body + "/", "rig": r, "weapon_id": wid, "held": held, "weapon": weapon,
			"type": GameDB.weapon_types.get(str(weapon.get("type", "")), {}) }


## 몸 폴더 안의 그림 (대표 머리 · 머리 위 덮개 · 카드 초상). 없으면 null
static func body_texture(look: Dictionary, file: String) -> Texture2D:
	var path := str(look.get("dir", "")) + file
	return load(path) as Texture2D if file != "" and ResourceLoader.exists(path) else null


## 카드 초상: 규격에 맞춘 art/sprites/portraits/<직업>.png (같은 캔버스 · 발바닥 · 머리 크기 — tools/art/portrait_norm.py, lint portrait)가 먼저,
## 없으면 몸 세트의 portrait.png (몸 · 머리 · 기본 무기를 합친 대기 모습). 둘 다 없으면 null
## 얼굴만 자른 초상 (프로필 칩 · 작은 아이콘): 두 눈 가운데(art/sprites/portraits/faces.json)를 가운데에 두고 side px 정사각.
## 눈은 자른 칸의 위에서 eye_share 높이에 온다 (아래로 턱 · 어깨가 조금 보이게). 눈 자리를 모르면 초상 위쪽 가운데
static func face(class_id: String, side: float, eye_share: float) -> Texture2D:
	var tex := portrait(class_id)
	if tex == null:
		return null
	var full := tex.get_size()
	var eyes := Vector2(full.x * 0.5, full.y * 0.4)
	var read: Variant = JsonIO.read(FACES_PATH)["data"]
	var faces: Dictionary = (read as Dictionary).get("faces", {}) if read is Dictionary else {}
	if faces.has(class_id):
		var at: Array = faces[class_id]
		eyes = Vector2(float(at[0]), float(at[1]))
	var crop := AtlasTexture.new()
	crop.atlas = tex
	crop.region = Rect2(eyes - Vector2(side * 0.5, side * eye_share), Vector2(side, side))
	return crop


static func portrait(class_id: String) -> Texture2D:
	for path: String in [SPRITE_DIR + "portraits/" + class_id + ".png", SPRITE_DIR + body_id(class_id) + "/portrait.png"]:
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


static func held_texture(held: Dictionary) -> Texture2D:
	if held.has("portrait_weapon"):
		var path := str(held["portrait_weapon"])
		return load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex(str(held.get("held", "")))


static func glow_texture(held: Dictionary) -> Texture2D:
	if held.has("portrait_weapon"):
		return held_texture(held)
	return _tex(str(held.get("glow", "")))


## 등급 빛: [색, 세기]. 세기는 balance equip.rarity_glow
static func glow_of(weapon: Dictionary) -> Array:
	var strengths: Dictionary = GameDB.bal("equip.rarity_glow", {})
	var strength := float(strengths.get(str(weapon.get("rarity", "common")), 0.0))
	return [Color.from_string(str(weapon.get("glow", "#ffffff")), Color.WHITE), strength]


## 그림이 바뀌었을 때 (개발용 자동 갱신)
static func clear_cache() -> void:
	_rigs.clear()
	_held.clear()
	_held_loaded = false


static func _tex(file: String) -> Texture2D:
	var path := WEAPON_DIR + file
	return load(path) as Texture2D if file != "" and ResourceLoader.exists(path) else null
