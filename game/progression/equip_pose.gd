## 용사 무기 착용 계산 (docs/DESIGN_HERO_EQUIP.md 5장). 노드를 모르는 순수 함수 — 로비(HeroPreview, 2D)와 전투(HeroRig, 3D)가 같이 쓴다.
## 좌표는 몸 프레임 픽셀(왼쪽 위 0, 아래로 +y), 각도는 위 = 0 · 시계 방향 +(도).
## 무기 그림은 끝이 위로 선 그림(art/weapons/held, tools/art/gen_weapons.py). 손잡이(grip)를 주먹(main)에 맞추고 deg 만큼 돌린다.
## 주먹 샌드위치: 무기를 세 토막으로 — 손잡이 토막은 몸 뒤, 머리(날·수정)는 layer, 꼬리(손잡이 끝·폼멜)는 tail 이
## front 면 몸 앞, back 이면 몸 뒤 (tail 이 없으면 layer 를 따른다). 검을 옆구리에 들면 폼멜은 손목 뒤로 숨는다.
## 손 자리(main)는 몸 그림의 주먹 구멍 한가운데, 손잡이 토막은 그 프레임에서 잰 주먹 범위(rig frames.N.fist = [끝 쪽, 손잡이 끝 쪽] 프레임 px,
## 구멍이 주먹 한가운데가 아닐 수 있어 양쪽을 따로) — 없으면 용사 기본 주먹 길이 fist 를 가운데에서 절반씩.
## 무기를 원래 그림의 무기 자리에 맞추면 AI 가 다시 그린 주먹과 어긋나 가드가 주먹을 덮고(손이 잘려 보임) 손잡이가 주먹 밖으로 나왔다.
class_name EquipPose
extends RefCounted

const PARTS: Array[String] = ["grip", "head", "tail"]
const WHOLE: Array[String] = ["whole"]
const WITH_TAIL: Array[String] = ["whole", "tail"]
const EASES: Array[String] = ["linear", "in", "out", "in_out"]
## 겹 순서 (카메라 쪽 거리, 몸 = 0). 전투(HeroRig)는 equip.layer_gap 을 곱해 쓰고, 로비(HeroPreview)는 z_index 로 바꿔 쓴다
const LAYER_GLOW := -3.0
const LAYER_BACK := -2.0
const LAYER_GRIP := -1.0
## 머리와 몸이 한 그림일 때는 궤적을 몸 뒤로 보내 얼굴을 가리지 않게 한다.
const LAYER_TRAIL_BACK := -0.5
const LAYER_TRAIL := 0.5
const LAYER_HEAD := 1.0
## 주먹이 머리 위 덮개 안에 있는 프레임(head.fist_over)의 손잡이: 머리 위 · 덮개 아래 — 주먹 구멍으로 머리가 아니라 손잡이가 보인다
const LAYER_GRIP_OVER := 1.25
const LAYER_OVER := 1.5
const LAYER_FRONT := 2.5


## 긴 장비도 보통 한 장으로 그린다. 몸에 가려지는 자루가 있을 때만 두 번째 영역을 켠다.
static func parts_of(held: Dictionary) -> Array[String]:
	if not held.has("portrait_weapon"):
		return PARTS
	return WITH_TAIL if held.get("split_tail", false) else WHOLE


## 공격 중엔 손목과 장비가 한 궤도를 따른다. 시작·끝은 실제로 이어지는 걸음이나 대기 자세다.
## 몸에 손이 그려진 대기·달리기에서는 그림의 손 좌표를 그대로 쓴다.
static func frame_at(rig: Dictionary, keys: Array, index: int, progress: float, entry := {}, resume := {}) -> Dictionary:
	if index < 0 or index >= keys.size():
		return {}
	var frames: Dictionary = rig.get("frames", {})
	var key: Dictionary = frames.get(str(keys[index]), {})
	if key.has("shoulder"):
		var tween := _attack_frame(rig, keys, index, progress, entry, resume)
		var last := index + 1 == keys.size()
		var shoulder := vec(key["shoulder"], Vector2.ZERO)
		if key.has("cast"):
			var first: Dictionary = frames[str(keys.front())]
			var release: Dictionary = frames[str(keys[2])]
			var t := lerpf(key["cast"][0], key["cast"][1], progress)
			var weight := smoothstep(0.0, 1.0, t if key.has("windup") else 1.0 - t)
			shoulder = vec(first["shoulder"], shoulder).lerp(vec(release["shoulder"], shoulder), weight)
		elif progress > 0.5 and not last:
			var next_key: Dictionary = frames[str(keys[index + 1])]
			shoulder = shoulder.lerp(vec(next_key["shoulder"], shoulder), 0.5 * smoothstep(0.5, 1.0, progress))
		elif progress < 0.5 and index > 0:
			var previous: Dictionary = frames[str(keys[index - 1])]
			shoulder = shoulder.lerp(vec(previous["shoulder"], shoulder), 0.5 * smoothstep(0.5, 1.0, 1.0 - progress))
		tween["shoulder"] = [shoulder.x, shoulder.y]
		return tween
	if not rig.has("anchors") or key.is_empty() or index + 1 >= keys.size():
		return key
	var following: Dictionary = frames.get(str(keys[index + 1]), {})
	if following.get("main") != key["main"] or following.get("weapon_flip") != key.get("weapon_flip"):
		return key
	var pose := key.duplicate()
	var start := float(key["deg"])
	var turn := wrapf(float(following["deg"]) - start, -180.0, 180.0)
	pose["deg"] = start + turn * smoothstep(0.0, 1.0, progress)
	return pose


static func _attack_frame(rig: Dictionary, keys: Array, index: int, progress: float, entry: Dictionary, resume: Dictionary) -> Dictionary:
	var frames: Dictionary = rig["frames"]
	var key: Dictionary = frames[str(keys[index])]
	var bias := float(rig["arm"]["bias"])
	var final_key: Dictionary = frames[str(keys.back())]
	var rest: Dictionary = final_key["rest"]
	var cross_body := _opposite_side(entry, rest, bias)
	if key.has("cast"):
		var hit: Dictionary = frames[str(keys[2])]
		var source := rest if entry.is_empty() else entry
		var destination := rest if resume.is_empty() else resume
		return _cast(key, source, hit, destination, rest, progress, bias)
	if key.has("slash"):
		return _slash(frames, keys, index, progress, entry, resume, rest, bias)
	if cross_body and key.get("layer") == "front" and key.get("arm_back", false):
		key = key.duplicate()
		key["arm_back"] = false
	if key.has("windup") and cross_body:
		var span: Array = key["windup"]
		var t := lerpf(span[0], span[1], progress)
		var first: Dictionary = frames[str(keys[0])]
		var hit: Dictionary = frames[str(keys[1 if first.has("lift") else 2])]
		return _cross_body(key, entry, hit, rest, t, bias)
	if key.has("recovery") and not resume.is_empty() and (resume["main"] != rest["main"] or _bearing(resume, bias) != _bearing(rest, bias)):
		var span: Array = key["recovery"]
		var t := lerpf(span[0], span[1], progress)
		if keys.size() <= 4:
			t = clampf((t - 0.08) / 0.92, 0.0, 1.0)
		if _opposite_side(resume, rest, bias):
			return _cross_body(key, frames[str(keys[-2])], resume, rest, t, bias)
		return swing(key, frames[str(keys[-2])], resume, t, bias)
	var start := entry if index == 0 and not entry.is_empty() else key
	var target: Dictionary = key["rest"] if index + 1 == keys.size() else frames[str(keys[index + 1])]
	if key.has("lift"):
		if progress < 0.46:
			return swing(key, start, key["lift"], progress / 0.46, bias)
		return swing(key, key["lift"], target, (progress - 0.46) / 0.54, bias)
	return swing(key, start, target, progress, bias)


## 0 준비, 1 베기 시작, 2 적중, 3 이후 회수. 적중 때는 속도를 0으로 되돌리지 않는다.
## 두 구간의 실제 길이로 접선 크기를 나눠 손목과 날이 몸 자세가 바뀌는 순간에도 같은 속도로 지나간다.
static func _slash(frames: Dictionary, keys: Array, index: int, t: float, entry: Dictionary, resume: Dictionary, rest: Dictionary, bias: float) -> Dictionary:
	var key: Dictionary = frames[str(keys[index])]
	var guard: Dictionary = frames[str(keys[1])]
	var hit: Dictionary = frames[str(keys[2])]
	var finish: Dictionary = frames[str(keys[3])]
	var turning := index < 2 and _opposite_side(entry, rest, bias)
	if index == 0 and not turning:
		return swing(key, rest if entry.is_empty() else entry, guard, t, bias)
	if index >= 3:
		var end := rest if resume.is_empty() else resume
		var span: Array = key["recovery"]
		var u := t if keys.size() == 4 else lerpf(span[0], span[1], t)
		var pose := swing(key, finish, end, u, bias)
		var k := smoothstep(0.0, 1.0, u)
		pose["main"][1] -= float(key.get("return_lift", 0.0)) * 4.0 * k * (1.0 - k)
		return pose
	var weight := float(key["slash"])
	var next: Dictionary = hit if index < 2 else finish
	var source := key
	var low_turn := turning and absf(_bearing(entry, bias)) > 80.0
	if low_turn:
		var ready := guard.duplicate()
		var side := -1.0 if key["left"] else 1.0
		ready["deg"] = float(hit["deg"]) - side * 32.0
		if index == 0:
			var turn := swing(key, entry, ready, t, bias)
			var start_angle := _bearing(entry, bias)
			var finish_angle := _bearing(ready, bias) - side * 360.0
			turn["deg"] = lerpf(start_angle, finish_angle, smoothstep(0.0, 1.0, t)) + float(key["deg"]) - _bearing(key, bias)
			return turn
		source = ready
	elif turning:
		var span: Array = key["windup"]
		t = lerpf(span[0], span[1], t)
		weight = float(guard["slash"]) / (1.0 - float(guard["windup"][0]))
		source = entry
	var pose := swing(key, source, next, t, bias)
	if turning and not low_turn:
		var k := smoothstep(0.0, 1.0, t)
		pose["deg"] = lerpf(_bearing(entry, bias), _bearing(hit, bias), k) + float(key["deg"]) - _bearing(key, bias)
		var waist := maxf(float(rest["main"][1]), float(hit["main"][1]) * 1.28)
		pose["main"][0] = lerpf(entry["main"][0], hit["main"][0], smoothstep(0.0, 0.88, t))
		pose["main"][1] = lerpf(pose["main"][1], waist, 4.0 * k * (1.0 - k))
	var tangent := (t * t * (t - 1.0) if index < 2 else t * (1.0 - t) * (1.0 - t)) * weight
	var delta := vec(finish["main"], Vector2.ZERO) - vec(guard["main"], Vector2.ZERO)
	pose["main"][0] += delta.x * tangent
	pose["main"][1] += delta.y * tangent
	pose["deg"] += (_bearing(finish, bias) - _bearing(guard, bias)) * tangent * 1.35
	return pose


## 발사점 양쪽을 각각 하나의 곡선으로 잇는다. 준비와 회수 도중에 그림이 바뀌어도 손의 속도를 초기화하지 않는다.
static func _cast(key: Dictionary, entry: Dictionary, hit: Dictionary, resume: Dictionary, rest: Dictionary, progress: float, bias: float) -> Dictionary:
	var prepare := key.has("windup")
	var start := entry if prepare else hit
	var end := hit if prepare else resume
	var t := lerpf(key["cast"][0], key["cast"][1], progress)
	var pose: Dictionary
	if _opposite_side(entry if prepare else resume, rest, bias):
		pose = _cross_body(key, start, end, rest, t, bias)
	else:
		pose = swing(key, start, end, t, bias)
		var lift := 0.0 if key.get("arm_back", false) else (0.28 if prepare else 0.08)
		var reach := vec(start["main"], Vector2.ZERO).distance_to(vec(end["main"], Vector2.ZERO))
		pose["main"][1] -= reach * lift * sin(PI * t)
	if key.has("tail_overlap"):
		var tuck := smoothstep(0.0, 0.5, t if prepare else 1.0 - t)
		pose["exposed_tail"] = 1.0 - tuck
	return pose


static func _opposite_side(pose: Dictionary, rest: Dictionary, bias: float) -> bool:
	if pose.is_empty():
		return false
	if bias != 0.0:
		return bool(pose.get("weapon_flip", false)) != bool(rest.get("weapon_flip", false))
	return _bearing(pose, bias) * _bearing(rest, bias) < 0.0


## 반대편으로 돌 때 위로 선 장비는 허리 높이에서 넘긴다. 단검처럼 아래로 도는 장비는 곧장 전달한다.
static func _cross_body(key: Dictionary, start: Dictionary, end: Dictionary, rest: Dictionary, t: float, bias: float) -> Dictionary:
	var pose := swing(key, start, end, t, bias)
	var turn := wrapf(_bearing(end, bias) - _bearing(start, bias), -180.0, 180.0)
	if not key.get("arm_back", false) and cos(deg_to_rad(_bearing(start, bias) + 0.5 * turn)) > 0.0:
		var middle_y := 0.5 * (float(start["main"][1]) + float(end["main"][1]))
		var dip := maxf(0.0, float(rest["main"][1]) - middle_y)
		pose["main"][1] += dip * sin(PI * t)
	return pose


## 비대칭 그림은 좌우 반전할 때 원화의 기울기도 반대가 된다. 그림이 아니라 손→끝의 각도를 잇는다.
static func _bearing(pose: Dictionary, bias: float) -> float:
	return float(pose["deg"]) + (-bias if pose.get("weapon_flip", false) else bias)


static func swing(key: Dictionary, a: Dictionary, b: Dictionary, progress: float, bias: float) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	var k := smoothstep(0.0, 1.0, t) if key.has("cast") or key.has("slash") else lerpf(t, smoothstep(0.0, 1.0, t), 0.58)
	var hand := vec(a["main"], Vector2.ZERO).lerp(vec(b["main"], Vector2.ZERO), k)
	var angle := _bearing(a, bias)
	var turn := wrapf(_bearing(b, bias) - angle, -180.0, 180.0)
	var out := key.duplicate()
	out["main"] = [hand.x, hand.y]
	out["deg"] = angle + turn * k - (-bias if key.get("weapon_flip", false) else bias)
	return out


## 손에 든 무기 배율 (무기 그림 px → 몸 프레임 px). 길이 = 몸 높이 × 종류 length × 무기 scale (max_length 상한)
static func scale_of(held: Dictionary, type_def: Dictionary, weapon_def: Dictionary, frame_h: float, max_length: float) -> float:
	if held.has("portrait_weapon"):
		return 1.0
	var length := float(held.get("end_y", 0)) - float(held.get("tip_y", 0))
	if length <= 0.0 or frame_h <= 0.0:
		return 0.0
	var ratio := minf(float(type_def.get("length", 0.5)) * float(weapon_def.get("scale", 1.0)), max_length)
	return frame_h * maxf(ratio, 0.01) / length


## 무기 토막(solve 의 pieces 하나)의 겹. rig_frame 은 그 프레임 (head.fist_over 를 본다)
static func layer_of(piece: Dictionary, rig_frame: Dictionary) -> float:
	if str(piece.get("part", "")) == "grip":
		if rig_frame.get("arm_back", false):
			return LAYER_BACK
		return LAYER_GRIP_OVER if bool((rig_frame.get("head", {}) as Dictionary).get("fist_over", false)) else LAYER_GRIP
	return LAYER_BACK if bool(piece.get("behind", false)) else LAYER_FRONT


## 곡선 (0 → 1): in · out · in_out · linear — 탄이 무기 끝에서 제 높이로 내려오는 곡선 등
static func ease_t(kind: String, t: float) -> float:
	match kind:
		"in":
			return t * t * t
		"out":
			return 1.0 - pow(1.0 - t, 3.0)
		"in_out":
			return t * t * (3.0 - 2.0 * t)
	return t


## 한 프레임의 무기 모습. rig_frame: { main: [x, y], deg, layer, tail, fist([끝 쪽, 손잡이 끝 쪽] 주먹 범위, 선택) }, fist: 주먹 길이 기본값(프레임 px), held: weapons.json 항목, s: scale_of.
## 돌려줌: { pieces: [{ part, region: Rect2(무기 그림 px), center: Vector2(프레임 px), deg, behind: bool }],
##           tip, blade, center, grip: Vector2(프레임 px), deg, flip }   — 돌려준 flip 을 무기 그림과 광원에 적용한다.
static func solve(rig_frame: Dictionary, fist: float, held: Dictionary, s: float, frame_size: Vector2, flip: bool, deg_add: float = 0.0) -> Dictionary:
	if rig_frame.is_empty() or held.is_empty() or s <= 0.0:
		return {}
	var main := vec(rig_frame.get("main"), frame_size * 0.5)
	var deg := float(rig_frame.get("deg", 0.0)) + deg_add
	var size := vec(held.get("size"), Vector2.ONE)
	var grip := vec(held.get("grip"), size * 0.5)
	if held.has("portrait_weapon"):
		var weapon_flip := bool(rig_frame.get("weapon_flip", false))
		var tip_px := _mirror(vec(held["tip"], grip), size, weapon_flip)
		grip = _mirror(grip, size, weapon_flip)
		var angle := -deg if flip else deg
		var behind := bool(rig_frame.get("behind", not bool(held.get("front", false))))
		var c := _mirror(place(size * 0.5, main, grip, deg, s), frame_size, flip)
		var front := { "part": "whole", "region": Rect2(Vector2.ZERO, size), "center": c,
				"deg": angle, "behind": behind }
		var layers: Array[Dictionary] = [front]
		if held.get("split_tail", false) and rig_frame.get("tail_behind", false):
			var cut := grip.y
			if rig_frame.has("tail_overlap"):
				cut = lerpf(grip.y + float(rig_frame["tail_overlap"]), size.y - 1.0, float(rig_frame.get("exposed_tail", 0.0)))
			var top := Rect2(0, 0, size.x, cut)
			var tail := Rect2(0, cut, size.x, size.y - cut)
			front["region"] = top
			front["center"] = _mirror(place(top.get_center(), main, grip, deg, s), frame_size, flip)
			layers.append({ "part": "tail", "region": tail, "deg": angle, "behind": true,
					"center": _mirror(place(tail.get_center(), main, grip, deg, s), frame_size, flip) })
		return { "pieces": layers,
				"tip": _mirror(place(tip_px, main, grip, deg, s), frame_size, flip),
				"blade": _mirror(place(grip.move_toward(tip_px, fist * 0.5), main, grip, deg, s), frame_size, flip),
				"center": c, "grip": _mirror(main, frame_size, flip), "deg": angle, "flip": weapon_flip != flip, "back": behind }
	var span := vec(rig_frame.get("fist"), Vector2.ONE * maxf(0.0, fist) * 0.5)
	var cut_a := clampf(grip.y - maxf(0.0, span.x) / s, 0.0, size.y)
	var cut_b := clampf(grip.y + maxf(0.0, span.y) / s, cut_a, size.y)
	var bands := { "grip": Vector2(cut_a, cut_b), "head": Vector2(0.0, cut_a), "tail": Vector2(cut_b, size.y) }
	var back := str(rig_frame.get("layer", "front")) == "back"
	var tail_back := str(rig_frame.get("tail", rig_frame.get("layer", "front"))) == "back"
	var pieces: Array[Dictionary] = []
	for part: String in PARTS:
		var band: Vector2 = bands[part]
		if band.y - band.x <= 0.001:
			continue
		var c := place(Vector2(size.x * 0.5, (band.x + band.y) * 0.5), main, grip, deg, s)
		pieces.append({ "part": part, "region": Rect2(0.0, band.x, size.x, band.y - band.x), "center": _mirror(c, frame_size, flip),
				"deg": -deg if flip else deg, "behind": part == "grip" or (part == "head" and back) or (part == "tail" and tail_back) })
	var tip := place(Vector2(grip.x, float(held.get("tip_y", 0.0))), main, grip, deg, s)
	var blade := place(Vector2(grip.x, cut_a), main, grip, deg, s)
	var center := place(size * 0.5, main, grip, deg, s)
	return {
		"pieces": pieces, "tip": _mirror(tip, frame_size, flip), "blade": _mirror(blade, frame_size, flip),
		"center": _mirror(center, frame_size, flip), "grip": _mirror(main, frame_size, flip),
		"deg": -deg if flip else deg, "flip": flip, "back": back,
	}


## 머리 겹 자리 (몸 · 얼굴 · 무기 세 겹의 얼굴): 대표 머리 그림의 목 자리(anchor)를 그 프레임의 목(main)에, deg 만큼 돌리고 scale 배.
## head_frame: rig frames.N.head { variant, main, deg, scale }, head_meta: rig heads[variant] { file, anchor, size }.
## 돌려줌: { variant, center: 머리 그림 가운데의 프레임 px, deg, scale } — flip 이면 좌우 반전 (그림은 flip_h)
static func head_place(head_frame: Dictionary, head_meta: Dictionary, frame_size: Vector2, flip: bool) -> Dictionary:
	if head_frame.is_empty() or head_meta.is_empty():
		return {}
	var size := vec(head_meta.get("size"), Vector2.ONE)
	var anchor := vec(head_meta.get("anchor"), size * 0.5)
	var main := vec(head_frame.get("main"), frame_size * 0.5)
	var deg := float(head_frame.get("deg", 0.0))
	var scale := float(head_frame.get("scale", 1.0))
	var c := place(size * 0.5, main, anchor, deg, scale)
	return { "variant": str(head_frame.get("variant", "")), "center": _mirror(c, frame_size, flip), "deg": -deg if flip else deg, "scale": scale }


## 무기 그림의 점 p → 프레임 px (손잡이를 main 에, s 배, deg 만큼 시계 방향)
static func place(p: Vector2, main: Vector2, grip: Vector2, deg: float, s: float) -> Vector2:
	return main + ((p - grip) * s).rotated(deg_to_rad(deg))


static func vec(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback


static func _mirror(p: Vector2, frame_size: Vector2, flip: bool) -> Vector2:
	return Vector2(frame_size.x - p.x, p.y) if flip else p
