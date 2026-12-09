## art/sprites/<id>/ 의 프레임과 <id>.json 으로 만든 빌보드 스프라이트. 발밑이 노드 원점에 오고, 높이는 월드 단위로 맞춘다.
## 그림이 없으면 null 을 돌려주므로 호출하는 쪽은 도형으로 대신한다.
class_name SpriteVisual
extends AnimatedSprite3D

const SPRITE_DIR := "res://art/sprites/"

static var _cache: Dictionary = {}

var _once_t := 0.0
var _base_anim := &"idle"


static func create(id: String, world_height: float) -> SpriteVisual:
	var data: Dictionary = _load(id)
	if data.is_empty():
		return null
	var v := SpriteVisual.new()
	v.sprite_frames = data["frames"]
	v.pixel_size = world_height / float(data["frame_h"])
	v.offset = Vector2(0, float(data["frame_h"]) * 0.5)
	v.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	v.shaded = false
	v.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	v.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.play(&"idle")
	return v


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
	for anim: String in anims:
		var a: Dictionary = anims[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, float(a.get("fps", 8)))
		frames.set_animation_loop(anim, bool(a.get("loop", true)))
		for i: Variant in a["frames"]:
			var tex := load(SPRITE_DIR + "%s/frame_%02d.png" % [id, int(i)]) as Texture2D
			if tex == null:
				GameLog.error("Sprite", "'%s' 프레임 %d 로드 실패" % [id, int(i)])
				continue
			frames.add_frame(anim, tex)
	if not frames.has_animation(&"idle"):
		GameLog.warn_once("sprite-idle:" + id, "Sprite", "'%s' 에 idle 애니메이션 없음" % id)
		_cache[id] = {}
		return {}
	var data := { "frames": frames, "frame_h": int(meta.get("frame_h", 256)) }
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


func face(dir_x: float) -> void:
	if absf(dir_x) > 0.05:
		flip_h = dir_x < 0.0


func _process(delta: float) -> void:
	if _once_t > 0.0:
		_once_t -= delta
		if _once_t <= 0.0:
			play(_base_anim)
