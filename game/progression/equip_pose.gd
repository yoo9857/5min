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


## 손에 든 무기 배율 (무기 그림 px → 몸 프레임 px). 길이 = 몸 높이 × 종류 length × 무기 scale (max_length 상한)
static func scale_of(held: Dictionary, type_def: Dictionary, weapon_def: Dictionary, frame_h: float, max_length: float) -> float:
	var length := float(held.get("end_y", 0)) - float(held.get("tip_y", 0))
	if length <= 0.0 or frame_h <= 0.0:
		return 0.0
	var ratio := minf(float(type_def.get("length", 0.5)) * float(weapon_def.get("scale", 1.0)), max_length)
	return frame_h * maxf(ratio, 0.01) / length


## 무기 토막(solve 의 pieces 하나)의 겹. rig_frame 은 그 프레임 (head.fist_over 를 본다)
static func layer_of(piece: Dictionary, rig_frame: Dictionary) -> float:
	if str(piece.get("part", "")) == "grip":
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
##           tip, blade, center, grip: Vector2(프레임 px), deg, flip }   — flip 이면 좌우 반전된 값(그림도 flip_h 로 그린다)
static func solve(rig_frame: Dictionary, fist: float, held: Dictionary, s: float, frame_size: Vector2, flip: bool, deg_add: float = 0.0) -> Dictionary:
	if rig_frame.is_empty() or held.is_empty() or s <= 0.0:
		return {}
	var main := vec(rig_frame.get("main"), frame_size * 0.5)
	var deg := float(rig_frame.get("deg", 0.0)) + deg_add
	var size := vec(held.get("size"), Vector2.ONE)
	var grip := vec(held.get("grip"), size * 0.5)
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
