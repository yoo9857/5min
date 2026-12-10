## art/sprites/<id>/ 의 프레임과 <id>.json 으로 만든 빌보드 스프라이트. 발밑이 노드 원점에 오고, 높이는 월드 단위로 맞춘다.
## 그림이 없으면 null 을 돌려주므로 호출하는 쪽은 도형으로 대신한다.
class_name SpriteVisual
extends AnimatedSprite3D

const SPRITE_DIR := "res://art/sprites/"

static var _cache: Dictionary = {}

## 장면 조명에 맞춘 톤 (balance visual.billboard_tint). 스프라이트는 조명을 받지 않아서 그대로 두면 주변보다 쨍하고 떠 보인다.
## 맞음 번쩍임·무적 깜빡임 같은 효과는 set_tint / set_alpha 로 이 위에 곱한다 (modulate 를 직접 쓰지 말 것).
var grade := Color.WHITE
## 카메라 쪽으로 당기는 거리 (balance visual.billboard_pull). 카메라를 향한 판이라 경사면·언덕 기슭에서 앞쪽 땅이
## 그림 아래(발)를 가리는데, 시선 방향으로 조금 당기면 화면 위치는 거의 그대로이고 땅에 먹히지 않는다.
var pull := 0.0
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
	v.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	v.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.grade = world_grade()
	v.pull = maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0)))
	v.modulate = v.grade
	v.play(&"idle")
	return v


## 프레임 묶음 (그림이 없으면 빈 사전): { frames: SpriteFrames, frame_w, frame_h, indices: { 애니메이션: [프레임 번호] },
##   events: { 애니메이션: { hit: 그 애니메이션 안 몇 번째 프레임 } }, pad: Vector2(양옆, 머리 위 여백), content_h: 여백을 뺀 키(크기 기준) }
## 용사 리그(HeroRig · HeroPreview)가 프레임 번호로 손 이음점을, hit 로 타격 순간을 찾는다.
## 여백(pad)은 치켜든 주먹·무기 자리 — 캐릭터 크기는 content_h 로 맞추므로 여백을 늘려도 커지거나 작아지지 않는다.
static func frames_of(id: String) -> Dictionary:
	return _load(id)


static func world_grade() -> Color:
	var t: Variant = GameDB.bal("visual.billboard_tint", [1.0, 1.0, 1.0])
	return Color(float(t[0]), float(t[1]), float(t[2])) if t is Array and (t as Array).size() >= 3 else Color.WHITE


func set_tint(c: Color) -> void:
	modulate = Color(c.r * grade.r, c.g * grade.g, c.b * grade.b, modulate.a)


func set_alpha(a: float) -> void:
	modulate.a = a


## 그림이 바뀌었을 때 (개발용 자동 갱신) 다음 생성부터 새로 읽게
static func clear_cache() -> void:
	_cache.clear()


static func _load(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var meta_path := SPRITE_DIR + id + "/" + id + ".json"
	var res := JsonIO.read(meta_path)
	var meta: Variant = res["data"]
	if not (meta is Dictionary) or not (meta as Dictionary).has("anims"):
		GameLog.warn_once("sprite:" + id, "Sprite", "'%s' 스프라이트 없음 → 도형으로 표시 (%s)" % [id, res["error"]])
		_cache[id] = {}
		return {}
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var anims: Dictionary = meta["anims"]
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
		for k: int in list.size():
			var i := int(list[k])
			var tex := load(SPRITE_DIR + "%s/frame_%02d.png" % [id, i]) as Texture2D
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
			"indices": indices, "events": events, "pad": Vector2(float(pad[0]), float(pad[1])),
			"content_h": maxf(1.0, float(frame_h) - float(pad[1])) }
	_cache[id] = data
	return data


## 평소 동작 (idle / run). 한 번짜리 동작이 끝나면 이걸로 돌아간다.
func set_base_anim(anim: StringName) -> void:
	if not sprite_frames.has_animation(anim):
		anim = &"idle"
	_base_anim = anim
	if _once_t <= 0.0 and animation != anim:
		play(anim)


func play_once(anim: StringName, sec: float) -> void:
	if not sprite_frames.has_animation(anim):
		return
	_once_t = sec
	play(anim)


## 발밑(부모 원점) 기준으로 카메라 쪽 pull 만큼. 부모(용사·몬스터·타워)는 회전하지 않으므로 global - local = 발밑.
func _pull_toward_camera() -> void:
	if pull <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_inside_tree():
		return
	var feet := global_position - position
	position = (cam.global_position - feet).normalized() * pull


func face(dir_x: float) -> void:
	if absf(dir_x) > 0.05:
		flip_h = dir_x < 0.0


func _process(delta: float) -> void:
	_pull_toward_camera()
	if _once_t > 0.0:
		_once_t -= delta
		if _once_t <= 0.0:
			play(_base_anim)
