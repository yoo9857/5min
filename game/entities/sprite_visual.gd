## art/sprites/<id>/ 의 프레임과 <id>.json 으로 만든 빌보드 스프라이트. 발밑이 노드 원점에 오고, 높이는 월드 단위로 맞춘다.
## 그림이 없으면 null 을 돌려주므로 호출하는 쪽은 도형으로 대신한다.
class_name SpriteVisual
extends AnimatedSprite3D

## 그림 바닥에서 발까지 (px). 바닥을 찍는 무기가 발보다 내려가는 마물은 json 의 foot 이 이보다 크다
const FOOT := 8.0
const SPRITE_DIR := "res://art/sprites/"
const AnimLength := preload("res://core/anim_length.gd")
const SHARP := preload("res://game/entities/sharp_sheet.gd")
## 로비에서 목록을 훑어도 모든 직업의 전체 동작을 메모리에 쌓아 두지 않는다.
const BODY_CACHE_LIMIT := 3

static var _cache: Dictionary = {}
static var _recent_bodies: Array[String] = []

## 장면 조명에 맞춘 톤 (balance visual.billboard_tint). 스프라이트는 조명을 받지 않아서 그대로 두면 주변보다 쨍하고 떠 보인다.
## 맞음 번쩍임·무적 깜빡임 같은 효과는 set_tint / set_alpha 로 이 위에 곱한다 (modulate 를 직접 쓰지 말 것).
var grade := Color.WHITE
## 카메라 쪽으로 당기는 거리 (balance visual.billboard_pull). 카메라를 향한 판이라 경사면·언덕 기슭에서 앞쪽 땅이
## 그림 아래(발)를 가리는데, 시선 방향으로 조금 당기면 화면 위치는 거의 그대로이고 땅에 먹히지 않는다.
var pull := 0.0
## 카메라와 발밑 사이가 이만큼(월드) 바뀌기 전에는 당긴 자리를 다시 정하지 않는다: 카메라가 20 넘게 떨어져 있어 그 차이는 화면의 반 점도 안 된다
const PULL_STEP := 0.1
var _pulled_from := Vector3.INF
var _pulled_by := 0.0
var _once_t := 0.0
var _base_anim := &"idle"


static func create(id: String, world_height: float) -> SpriteVisual:
	var data: Dictionary = _load(id)
	if data.is_empty():
		return null
	var v := SpriteVisual.new()
	v.sprite_frames = data["frames"]
	v.pixel_size = world_height / float(data["content_h"])
	v.offset = Vector2(0, float(data["frame_h"]) * 0.5)
	v.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	v.shaded = false
	v.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	v.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.grade = world_grade()
	v.pull = maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0)))
	v.modulate = v.grade
	v.play(&"idle")
	return v


## 프레임 묶음 (그림이 없으면 빈 사전): { frames: SpriteFrames, frame_w, frame_h, indices: { 애니메이션: [프레임 번호] },
##   events: { 애니메이션: { hit: 그 애니메이션 안 몇 번째 프레임 } }, pad: Vector2(양옆, 머리 위 여백), content_h: 여백을 뺀 키(크기 기준) }
## 용사 리그(HeroRig · HeroPreview)가 프레임 번호로 손 이음점을, hit 로 타격 순간을 찾는다.
## scale = 기본 시트의 몇 배로 그린 그림인가 (두 배 시트는 2, sharp_sheet.gd). px 로 적은 거리는 이만큼 곱한다.
## 여백(pad)은 치켜든 주먹·무기 자리 — 캐릭터 크기는 content_h 로 맞추므로 여백을 늘려도 커지거나 작아지지 않는다.
static func frames_of(id: String) -> Dictionary:
	return _load(id)


static func world_grade() -> Color:
	var t: Variant = GameDB.bal("visual.billboard_tint", [1.0, 1.0, 1.0])
	return Color(float(t[0]), float(t[1]), float(t[2])) if t is Array and (t as Array).size() >= 3 else Color.WHITE


func set_tint(c: Color) -> void:
	modulate = Color(c.r * grade.r, c.g * grade.g, c.b * grade.b, modulate.a)


## 평소에는 알파 컷(DISCARD)으로 그려 깊이를 쓴다 → 뒤에 선 용사 · 몬스터를 제대로 가린다. Mobile 렌더러에서는 OPAQUE_PREPASS 가
## 깊이를 쓰지 않아 우선순위가 높은 용사가 앞의 몬스터 위에 그려졌다 (2026-12-17). 흐려지는 동안(나타남 · 사라짐)만 반투명으로 섞는다
func set_alpha(a: float) -> void:
	modulate.a = a
	var mode := SpriteBase3D.ALPHA_CUT_DISCARD if a >= 0.999 else SpriteBase3D.ALPHA_CUT_DISABLED
	if alpha_cut != mode:
		alpha_cut = mode


## 그림이 바뀌었을 때 (개발용 자동 갱신) 다음 생성부터 새로 읽게
static func clear_cache() -> void:
	_cache.clear()
	_recent_bodies.clear()


## 전장을 옮기거나 로비로 돌아올 때 이전 마물 시트를 전역 캐시에 쌓아 두지 않는다 (긴 밤 뒤에는 30 ~ 50 MB). 사용 중인 노드의 참조는 유지한다.
static func keep_monster_art(active: Array[String]) -> void:
	for id: String in _cache.keys():
		if (GameDB.FROST.is_kin(id) or GameDB.monsters.has(id)) and not id in active:
			_cache.erase(id)


## 손 위치만 다른 연속 자세는 같은 칸을 공유한다. 다른 칸은 한 텍스처의 독립된 영역이다.
## rects 가 있으면 빈 여백을 잘라 촘촘히 붙인 시트다 (tools/art/pack_sheets.py): 그림은 잘린 자리에서 읽고, 잘라 낸 여백은 margin 으로 돌려
## 크기 · 발 위치가 자르기 전과 같다. 그리는 넓이도 여백만큼 줄어든다
static func _atlas_frames(folder: String, page: Dictionary) -> Dictionary:
	if page.is_empty():
		return {}
	var texture := load(folder + str(page["file"])) as Texture2D
	var cell: Array = page["cell"]
	var size := Vector2(float(cell[0]), float(cell[1]))
	var columns := int(page["columns"])
	var regions := {}
	var by_index := {}
	var rects: Array = page.get("rects", [])
	for key: String in page["cells"]:
		var slot := int(page["cells"][key])
		if not regions.has(slot):
			var part := AtlasTexture.new()
			part.atlas = texture
			part.filter_clip = true
			part.region = Rect2(Vector2(slot % columns, floori(float(slot) / columns)) * size, size)
			if not rects.is_empty():
				var r: Array = rects[slot]
				part.region = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
				part.margin = Rect2(Vector2(float(r[4]), float(r[5])), size - part.region.size)
			regions[slot] = part
		by_index[int(key)] = regions[slot]
	return by_index


## 그림이 시트 어디에서 잘려 왔나 (시트를 직접 읽는 셰이더용): 시트, 자리(시작 uv · 크기 uv), 그림판 가운데가 칸 가운데에서 벗어난 거리(px, 위가 +)
static func cut_of(tex: Texture2D) -> Dictionary:
	var part := tex as AtlasTexture
	if part == null:
		return { "sheet": tex, "cell": Vector4(0.0, 0.0, 1.0, 1.0), "middle": Vector2.ZERO }
	var full := part.atlas.get_size()
	var middle := part.margin.position + (part.region.size - part.get_size()) * 0.5
	return { "sheet": part.atlas, "cell": Vector4(part.region.position.x / full.x, part.region.position.y / full.y,
			part.region.size.x / full.x, part.region.size.y / full.y), "middle": Vector2(middle.x, -middle.y) }


static func _load(id: String) -> Dictionary:
	if id.ends_with("_body") or id.begins_with("portrait_motion/"):
		_recent_bodies.erase(id)
		_recent_bodies.append(id)
		if _recent_bodies.size() > BODY_CACHE_LIMIT:
			_cache.erase(_recent_bodies.pop_front())
	if _cache.has(id):
		return _cache[id]
	var folder := SPRITE_DIR + id + "/"
	var meta_path := SHARP.meta_path(folder, id.get_file())
	var res := JsonIO.read(meta_path)
	var meta: Variant = res["data"]
	if not (meta is Dictionary) or not (meta as Dictionary).has("anims"):
		GameLog.warn_once("sprite:" + id, "Sprite", "'%s' 스프라이트 없음 → 도형으로 표시 (%s)" % [id, res["error"]])
		_cache[id] = {}
		return {}
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var anims: Dictionary = meta["anims"]
	var stride: Dictionary = {}
	var keep_head: Array = meta.get("keep_head", [])
	if FileAccess.file_exists(folder + "stride.json"):
		stride = JsonIO.read(folder + "stride.json")["data"]
		anims.merge(stride["anims"], true)
		keep_head.append_array(stride.get("keep_head", []))
	var cells := _atlas_frames(folder, stride.get("atlas", meta.get("atlas", {})))
	for page: Dictionary in meta.get("atlas_more", []):
		cells.merge(_atlas_frames(folder, page))
	var attack: Dictionary = stride.get("attack", {})
	if not attack.is_empty():
		anims.merge(attack["anims"], true)
		cells.merge(_atlas_frames(folder, attack["atlas"]))
		(stride["poses"] as Dictionary).merge(attack["poses"])
	var indices := {}
	var events := {}
	for anim: String in anims:
		var a: Dictionary = anims[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(a.get("fps", 8)))
		frames.set_animation_loop(anim, bool(a.get("loop", true)))
		var numbers: Array[int] = []
		var durations: Array = a.get("durations", [])
		var list: Array = a["frames"]
		var body := int(a.get("body", -1))
		for k: int in list.size():
			var i := int(list[k])
			var tex := cells.get(i) as Texture2D
			if tex == null:
				tex = load(folder + "frame_%02d.png" % (body if body >= 0 else i)) as Texture2D
			if tex == null:
				GameLog.error("Sprite", "'%s' 프레임 %d 로드 실패" % [id, i])
				continue
			frames.add_frame(anim, tex, maxf(0.05, float(durations[k])) if k < durations.size() else 1.0)
			numbers.append(i)
		indices[anim] = numbers
		if a.has("hit"):
			events[anim] = { "hit": int(a["hit"]) }
	if not frames.has_animation(&"idle"):
		GameLog.warn_once("sprite-idle:" + id, "Sprite", "'%s' 에 idle 애니메이션 없음" % id)
		_cache[id] = {}
		return {}
	var pad: Array = meta.get("pad", [0, 0])
	var frame_h := int(meta.get("frame_h", 256))
	var data := { "frames": frames, "frame_h": frame_h, "frame_w": int(meta.get("frame_w", frame_h)),
			"scale": float(meta.get("scale", 1.0)), "travel_px": float(stride.get("travel_px", meta.get("travel_px", 0.0))),
			"indices": indices, "events": events, "keep_head": keep_head, "pad": Vector2(float(pad[0]), float(pad[1])),
			"content_h": maxf(1.0, float(frame_h) - float(pad[1])), "foot": float(meta.get("foot", FOOT)), "stride_poses": stride.get("poses", {}),
			"arm": stride.get("arm", {}), "fingers": stride.get("fingers", {}), "drawn_arms": bool(stride.get("drawn_arms", false)) }
	_cache[id] = data
	return data


## 평소 동작 (idle / run). 한 번짜리 동작이 끝나면 이걸로 돌아간다.
func set_base_anim(anim: StringName) -> void:
	if not sprite_frames.has_animation(anim):
		anim = &"idle"
	_base_anim = anim
	if _once_t <= 0.0 and animation != anim:
		play(anim)


## 애니메이션 한 바퀴 길이 (초, speed_scale 1 기준)
func anim_length(anim: StringName) -> float:
	return AnimLength.of(sprite_frames, anim)


func reset_pose(anim: StringName) -> void:
	_once_t = 0.0
	speed_scale = 1.0
	_base_anim = anim
	flip_h = false
	stop()
	play(anim)


func play_once(anim: StringName, sec: float) -> void:
	if not sprite_frames.has_animation(anim):
		return
	var anim_sec := anim_length(anim)
	_once_t = sec if sec > 0.0 else anim_sec
	speed_scale = maxf(1.0, anim_sec / maxf(0.05, _once_t)) if anim_sec > 0.0 else 1.0
	stop()
	frame = 0
	frame_progress = 0.0
	play(anim)


## 발밑(부모 원점) 기준으로 카메라 쪽 pull 만큼. 부모(용사·몬스터·타워)는 회전하지 않으므로 global - local = 발밑.
## 자리를 막 옮겼다: 다음 프레임을 기다리지 않고 지금 카메라 쪽으로 당긴다 (한 프레임 동안 뒤의 것에 묻히지 않게)
func settle() -> void:
	_pulled_from = Vector3.INF
	_pull_toward_camera()


func _pull_toward_camera() -> void:
	if pull <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_inside_tree():
		return
	var away := cam.global_position - global_position + position
	if pull == _pulled_by and away.distance_squared_to(_pulled_from) < PULL_STEP * PULL_STEP:
		return
	_pulled_from = away
	_pulled_by = pull
	position = away.normalized() * pull


func face(dir_x: float) -> void:
	if absf(dir_x) > 0.05:
		flip_h = dir_x < 0.0


func _process(delta: float) -> void:
	_pull_toward_camera()
	if _once_t > 0.0:
		_once_t -= delta
		if _once_t <= 0.0:
			speed_scale = 1.0
			play(_base_anim)
