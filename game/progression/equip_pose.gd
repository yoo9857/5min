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
## 손잡이를 감싼 손가락: 앞모습에서는 무기보다도 앞
const LAYER_FINGERS := 2.75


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
		var first: Dictionary = frames[str(keys.front())]
		var rest: Dictionary = frames[str(keys.back())]["rest"]
		var arm: Dictionary = rig["arm"]
		var start := rest if entry.is_empty() else entry
		var end := rest if resume.is_empty() else resume
		var hit_index := int(arm["hit"])
		var hit: Dictionary = frames[str(keys[hit_index])]
		var step := index - hit_index
		var phase: Array = key["windup"] if step < 0 else arm["release"]
		var offset := maxi(0, step)
		var t := lerpf(phase[offset], phase[offset + 1], progress)
		var motion := _cast(key, first, start, hit, end, rest, t, arm)
		var lateral := sin(deg_to_rad(_bearing(hit, float(arm["bias"]))))
		var drive := float(arm.get("weight", 1.0))
		var lean := -t * t * (1.0 - t) if step < 0 else t * pow(1.0 - t, 3.0) * float(arm["return_ratio"])
		motion["lean"] = lateral * drive * lean * 0.28
		return motion
	if not rig.has("anchors") or key.is_empty() or index + 1 >= keys.size():
		return key
	var following: Dictionary = frames.get(str(keys[index + 1]), {})
	if key.has("sway"):
		var held_cel := key.duplicate()
		held_cel["deg"] = float(key["deg"]) + float(key["sway"]) * smoothstep(0.0, 1.0, progress)
		return held_cel
	if following.get("main") != key["main"] or following.get("weapon_flip") != key.get("weapon_flip"):
		return key
	var pose := key.duplicate()
	var start := float(key["deg"])
	var turn := wrapf(float(following["deg"]) - start, -180.0, 180.0)
	pose["deg"] = start + turn * smoothstep(0.0, 1.0, progress)
	return pose


## 어깨에서 먼저 힘을 주고 손목은 약간 늦게 따라온다. 양 끝에서 위치와 속도가 모두 0인 곡선.
static func _arc(t: float) -> float:
	return 16.0 * t * t * (1.0 - t) * (1.0 - t)


## 처음과 끝에서만 가감속한다. 중간 속도가 두 번 빨라졌다 느려지면 짧은 준비 동작이 튄다.
static func _travel(t: float) -> float:
	const RAMP := 0.20
	var edge := minf(t, 1.0 - t)
	var dist := edge * edge / (2.0 * RAMP) if edge < RAMP else edge - RAMP * 0.5
	dist /= 1.0 - RAMP
	return dist if t < 0.5 else 1.0 - dist


## 몸의 회전 → 위팔 → 아래팔. 선행량은 구간 양 끝에서 사라져 고속 재생과 프레임 건너뛰기에도 같은 자세를 얻는다.
static func _drive(a: Vector4, b: Vector4, t: float) -> Vector4:
	var k := _travel(t)
	var offset := k * (1.0 - k)
	var pose := a.lerp(b, k + 0.25 * offset)
	pose.z = lerpf(a.z, b.z, k + 0.10 * offset)
	pose.w = lerpf(a.w, b.w, k - 0.20 * offset)
	return pose


## 찌르기·시전. 몸 그림이 바뀌는 중에도 같은 시간축에서 회전한다.
static func _cast(key: Dictionary, first: Dictionary, entry: Dictionary, hit: Dictionary, resume: Dictionary, rest: Dictionary, t: float, arm: Dictionary) -> Dictionary:
	var prepare := key.has("windup")
	var bias := float(arm["bias"])
	var side := -1.0 if key["left"] else 1.0
	var base := entry if prepare else resume
	var turn := _opposite_side(base, rest, bias)
	var carry := HeroArm.joint_key(arm, first, base, turn)
	var contact := HeroArm.joint_key(arm, hit, hit)
	var joints := _drive(carry, contact, t) if prepare else _drive(contact, carry, t)
	var pose := swing(key, entry if prepare else hit, hit if prepare else resume, t, bias)
	var arc := _arc(t)
	var lift := deg_to_rad(float(arm["lift"])) * arc
	if turn:
		joints = _turn_pose(pose, joints, t if prepare else 1.0 - t, arm)
	elif prepare:
		joints.w -= lift
		joints.z += deg_to_rad(float(arm.get("draw_back", 0.0))) * _arc(minf(1.0, t * 1.32))
	else:
		joints.z += lift * 0.57
	var follow := float(arm["follow"]) * side
	if prepare:
		pose["deg"] -= follow * t * t * (1.0 - t) * 3.0
	else:
		pose["deg"] += follow * t * (1.0 - t) * (1.0 - t) * 3.0 * float(arm["return_ratio"])
	if key.get("tail_behind", false) and not base.get("behind", false):
		var tuck := smoothstep(0.0, 0.55, t if prepare else 1.0 - t)
		pose["exposed_tail"] = 1.0 - tuck
	return HeroArm.articulate(arm, pose, joints)


## 몸을 돌리는 구간. 0이면 이동 방향, 1이면 공격 방향이다.
## 주먹은 턱 아래로 낮춰 넘기고, 팔을 뻗기 전에 장비가 먼저 옆모습을 드러낸다.
static func _turn_pose(pose: Dictionary, joints: Vector4, amount: float, arm: Dictionary) -> Vector4:
	pose["reverse"] = amount < 0.44
	pose["turn_amount"] = amount
	pose["depth"] = smoothstep(0.04, 0.37, amount) * (1.0 - smoothstep(0.48, 0.82, amount))
	joints.y += HeroArm.link_length(arm["sleeve"]) * 0.72 * _arc(amount)
	return joints


static func _opposite_side(pose: Dictionary, rest: Dictionary, bias: float) -> bool:
	if pose.is_empty():
		return false
	if bias != 0.0:
		return bool(pose.get("weapon_flip", false)) != bool(rest.get("weapon_flip", false))
	return _bearing(pose, bias) * _bearing(rest, bias) < 0.0


## 회수 도중 이동 방향이 바뀌면 현재의 두 관절각을 이어 쓰고, 새 걸음의 손에 정확히 맞춘다.
static func redirect(arm: Dictionary, key: Dictionary, source: Dictionary, end: Dictionary, t: float) -> Dictionary:
	var pose := swing(key, source, end, t, float(arm["bias"]))
	var reverse := bool(end["socket"]["left"]) != bool(key["left"])
	var final := HeroArm.joint_key(arm, end["socket"], end, reverse)
	var joints := _drive(source["joints"], final, t)
	var wrist := JsonIO.vec2(pose["main"], Vector2.ZERO)
	pose["reverse"] = bool(source.get("reverse", false)) if t < 0.5 else reverse
	pose["depth"] = float(source.get("depth", 0.0)) * (1.0 - _travel(t))
	HeroArm.articulate(arm, pose, joints)
	var shift := wrist - JsonIO.vec2(pose["main"], Vector2.ZERO)
	joints.x += shift.x
	joints.y += shift.y
	return HeroArm.articulate(arm, pose, joints)


## 비대칭 그림은 좌우 반전할 때 원화의 기울기도 반대가 된다. 그림이 아니라 손→끝의 각도를 잇는다.
static func _bearing(pose: Dictionary, bias: float) -> float:
	return float(pose["deg"]) + (-bias if pose.get("weapon_flip", false) else bias)


## 걸음의 위아래 흔들림이 회전 방향을 뒤집지 않게 경로는 기준 자세로 고른다.
static func _reference(pose: Dictionary, bias: float) -> float:
	return _bearing(pose.get("reference", pose), bias)


static func swing(key: Dictionary, a: Dictionary, b: Dictionary, progress: float, bias: float) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	var k := _travel(t)
	var hand := JsonIO.vec2(a["main"], Vector2.ZERO).lerp(JsonIO.vec2(b["main"], Vector2.ZERO), k)
	var angle := _bearing(a, bias)
	var ref := _reference(b, bias) - _reference(a, bias)
	var turn := _bearing(b, bias) - angle + wrapf(ref, -180.0, 180.0) - ref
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


## 등을 보이는가 (11 · 12 · 1시로 갈 때). facing = HeroWings.direction (화면 방향, 위가 -y)
static func shows_back(facing: Vector2) -> bool:
	return facing.y < -0.3


## 무기 토막(solve 의 pieces 하나)의 겹. rig_frame 은 그 프레임 (head.fist_over 를 본다)
## 등을 보이면 무기는 몸 앞쪽 = 카메라 반대편이라, 그림마다 적힌 앞뒤와 상관없이 몸과 날개 뒤에 그린다
static func layer_of(piece: Dictionary, rig_frame: Dictionary, facing := Vector2.DOWN) -> float:
	if shows_back(facing):
		return LAYER_BACK
	if str(piece.get("part", "")) == "grip":
		if rig_frame.get("arm_back", false):
			return LAYER_BACK
		return LAYER_GRIP_OVER if bool((rig_frame.get("head", {}) as Dictionary).get("fist_over", false)) else LAYER_GRIP
	return LAYER_BACK if bool(piece.get("behind", false)) else LAYER_FRONT


## 무기를 감싸는 빛 · 불의 겹: 보이는 날의 바로 뒤. 늘 몸 뒤에 두면, 칼을 몸 앞에 들었을 때 불이 칼이 아니라 어깨에서 솟는다
static func aura_layer(pose: Dictionary, rig_frame: Dictionary, facing: Vector2) -> float:
	var top := LAYER_BACK
	for piece: Dictionary in pose.get("pieces", []):
		if str(piece.get("part", "")) != "grip":
			top = maxf(top, layer_of(piece, rig_frame, facing))
	return top - 0.25 if top > LAYER_BACK else LAYER_GLOW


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
## 몸을 돌리면서 장비가 카메라를 향할 때는 너비를 유지하고 손잡이에서 끝으로 향하는 축만 단축한다.
static func solve(rig_frame: Dictionary, fist: float, held: Dictionary, s: float, frame_size: Vector2, flip: bool, deg_add: float = 0.0) -> Dictionary:
	if rig_frame.is_empty() or held.is_empty() or s <= 0.0:
		return {}
	var pose := _place_weapon(rig_frame, fist, held, s, frame_size, flip, deg_add)
	var depth := float(rig_frame.get("depth", 0.0))
	var grip: Vector2 = pose["grip"]
	var axis: Vector2 = pose["tip"] - grip
	if depth > 0.0 and not axis.is_zero_approx():
		var along := axis.normalized()
		var amount := depth * clampf(1.0 - frame_size.y * 0.11 / axis.length(), 0.28, 0.76)
		var project := Transform2D(Vector2.RIGHT - along * (amount * along.x), Vector2.DOWN - along * (amount * along.y), Vector2.ZERO)
		for part: Dictionary in pose["pieces"]:
			part["center"] = grip + project * (part["center"] - grip)
		for point: String in ["center", "tip", "blade"]:
			pose[point] = grip + project * (pose[point] - grip)
		pose["projection"] = project
	return pose


static func _place_weapon(rig_frame: Dictionary, fist: float, held: Dictionary, s: float, frame_size: Vector2, flip: bool, deg_add: float) -> Dictionary:
	var main := JsonIO.vec2(rig_frame.get("main"), frame_size * 0.5)
	var deg := float(rig_frame.get("deg", 0.0)) + deg_add
	var size := JsonIO.vec2(held.get("size"), Vector2.ONE)
	var grip := JsonIO.vec2(held.get("grip"), size * 0.5)
	if held.has("portrait_weapon"):
		var weapon_flip := bool(rig_frame.get("weapon_flip", false))
		var tip_px := _mirror(JsonIO.vec2(held["tip"], grip), size, weapon_flip)
		grip = _mirror(grip, size, weapon_flip)
		var angle := -deg if flip else deg
		var behind := bool(rig_frame.get("behind", not bool(held.get("front", false))))
		var c := _mirror(place(size * 0.5, main, grip, deg, s), frame_size, flip)
		var front := { "part": "whole", "region": Rect2(Vector2.ZERO, size), "center": c,
				"deg": angle, "behind": behind }
		var layers: Array[Dictionary] = [front]
		if held.get("split_tail", false) and rig_frame.get("tail_behind", false):
			var cut := lerpf(grip.y + float(rig_frame.get("tail_overlap", 0.0)), size.y - 1.0, float(rig_frame.get("exposed_tail", 0.0)))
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
	var span := JsonIO.vec2(rig_frame.get("fist"), Vector2.ONE * maxf(0.0, fist) * 0.5)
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


## 무기 위에 덮는 손가락 조각 (팔까지 한 장으로 그린 근접 용사, hero_motion/swings.cjs). 뒷모습은 몸이 통째로 무기를 가리므로 조각이 없다.
## 돌려줌: { region: Rect2(fingers.png 의 px), center: Vector2(프레임 px) } — 없으면 빈 사전
static func fingers_of(rig: Dictionary, rig_frame: Dictionary, frame_size: Vector2, flip: bool) -> Dictionary:
	if not rig_frame.has("fingers") or not rig.has("fingers"):
		return {}
	var place_at: Array = rig_frame["fingers"]
	var sheet: Dictionary = rig["fingers"]
	var slot := int(place_at[0])
	var cell := int(sheet["size"])
	var columns := int(sheet["columns"])
	var spot := Vector2(slot % columns, floori(float(slot) / columns)) * cell
	return { "region": Rect2(spot, Vector2.ONE * cell), "center": _mirror(Vector2(float(place_at[1]), float(place_at[2])), frame_size, flip) }


## 머리 겹 자리 (몸 · 얼굴 · 무기 세 겹의 얼굴): 대표 머리 그림의 목 자리(anchor)를 그 프레임의 목(main)에, deg 만큼 돌리고 scale 배.
## head_frame: rig frames.N.head { variant, main, deg, scale }, head_meta: rig heads[variant] { file, anchor, size }.
## 돌려줌: { variant, center: 머리 그림 가운데의 프레임 px, deg, scale } — flip 이면 좌우 반전 (그림은 flip_h)
static func head_place(head_frame: Dictionary, head_meta: Dictionary, frame_size: Vector2, flip: bool) -> Dictionary:
	if head_frame.is_empty() or head_meta.is_empty():
		return {}
	var size := JsonIO.vec2(head_meta.get("size"), Vector2.ONE)
	var anchor := JsonIO.vec2(head_meta.get("anchor"), size * 0.5)
	var main := JsonIO.vec2(head_frame.get("main"), frame_size * 0.5)
	var deg := float(head_frame.get("deg", 0.0))
	var scale := float(head_frame.get("scale", 1.0))
	var c := place(size * 0.5, main, anchor, deg, scale)
	return { "variant": str(head_frame.get("variant", "")), "center": _mirror(c, frame_size, flip), "deg": -deg if flip else deg, "scale": scale }


## 무기 그림의 점 p → 프레임 px (손잡이를 main 에, s 배, deg 만큼 시계 방향)
static func place(p: Vector2, main: Vector2, grip: Vector2, deg: float, s: float) -> Vector2:
	return main + ((p - grip) * s).rotated(deg_to_rad(deg))


static func _mirror(p: Vector2, frame_size: Vector2, flip: bool) -> Vector2:
	return Vector2(frame_size.x - p.x, p.y) if flip else p


## 화면 방향 v(x 오른쪽, y 아래 = 월드 x · z)의 동작 그림 이름. 돌려줌 { anim, flip, alt, alt_flip }:
## anim = 그 방향을 직접 그린 그림, alt = 없을 때 반대쪽 그림을 뒤집어 대신 (뒤집으면 무기 든 손이 바뀌므로 직접 그린 쪽이 먼저).
## 둘 다 없으면 호출하는 쪽이 기본 그림(↘, 접미사 없는 이름)으로
static func dir_anims(base: StringName, v: Vector2) -> Dictionary:
	var sector := posmod(roundi(atan2(v.y, v.x) / (PI / 4.0)), 8)
	var table: Array = [["right", "right", false], ["", "", false], ["down", "down", false], ["down_left", "", true],
			["left", "right", true], ["up_left", "up_right", true], ["up", "up", false], ["up_right", "up_right", false]]
	var row: Array = table[sector]
	return { "anim": _dir_name(base, row[0]), "flip": false, "alt": _dir_name(base, row[1]), "alt_flip": bool(row[2]) }


static func _dir_name(base: StringName, suffix: String) -> StringName:
	return base if suffix == "" else StringName("%s_%s" % [base, suffix])


## 방향만 다른 같은 동작인가 (run · run_up_right)
static func same_motion(a: StringName, b: StringName) -> bool:
	return str(a).get_slice("_", 0) == str(b).get_slice("_", 0)
