## 용사 등의 빛 날개 (data/source/wings.csv): 능력치 없는 꾸미기. 가진 것 = Profile 의 뽑기 보유 칸 "wings", 단 것 = Profile.data["wings"].
## 모양은 깃 배열(WingPlumage)과 셰이더(wing_light.gdshaderinc)이고, 이 파일은 고르기 · 어깨 자리 · 움직임(Motion)을 전투(WingLight)와 로비(WingLight2D)에 똑같이 준다
class_name HeroWings
extends RefCounted

const POOL := "wings"
## 한 번도 고르지 않았으면 가진 날개를 저절로 단다 ("" = 떼어 냄)
const AUTO := "auto"
## 목에서 어깨뼈까지 (용사 그림 px)
const SHOULDER_DROP := 18.0
## 옆모습은 가슴 높이, 앞 · 뒤를 볼 때는 등 가운데에서 난다: 이만큼 더 아래
const SPINE_DROP := 26.0
const TALL := 420.0
## 옆모습에서 날개가 나는 자리가 그림 가운데보다 뒤에 있는 거리 (용사 그림 px): 어깨 뒤가 아니라 가슴에서 배어 나와 어깨를 감싼다 (사용자 2026-12-23)
const BACK := -2.0
## 사선에서는 등이 보는 반대쪽으로 이만큼 치우쳐 있다 (기사의 방패 한가운데로 잰 값)
const SLANT := 33.0
## 방향 그림 이름의 꼬리 → 보는 화면 방향 (꼬리 없음 = 오른쪽 아래, EquipPose.dir_anims)
const SUFFIXES := { "down": Vector2(0, 1), "down_left": Vector2(-1, 1), "left": Vector2(-1, 0), "up_left": Vector2(-1, -1),
		"up": Vector2(0, -1), "up_right": Vector2(1, -1), "right": Vector2(1, 0) }

static func owned() -> Array[String]:
	var out: Array[String] = []
	for id: String in GameDB.wings:
		if Profile.has(POOL, id):
			out.append(id)
	return out


## 지금 단 날개 ("" = 없음)
static func worn() -> String:
	var id := str(Profile.data.get(POOL, AUTO))
	if id == AUTO:
		return "" if Profile.owned(POOL, _first()) == 0 else _first()
	return id if GameDB.wings.has(id) and Profile.has(POOL, id) else ""


## 단다 ("" = 떼어 낸다)
static func wear(id: String) -> void:
	if id != "" and not Profile.has(POOL, id):
		return
	Profile.data[POOL] = id
	Profile.save_now()
	Events.wings_changed.emit(id)


static func title(id: String) -> String:
	return T.data("wing", id, "name", str((GameDB.wings.get(id, {}) as Dictionary).get("name", id)))


static func _first() -> String:
	for id: String in GameDB.wings:
		if Profile.owned(POOL, id) > 0:
			return id
	return ""


static func direction(anim: String, flip: bool) -> Vector2:
	var cut := anim.find("_")
	var v: Vector2 = SUFFIXES.get(anim.substr(cut + 1), Vector2.ONE) if cut >= 0 else Vector2.ONE
	return (Vector2(-v.x, v.y) if flip else v).normalized()


## 머리 꼭대기에서 어깨뼈까지 (프레임 px). 앞모습 그림에서 한 번만 잰다 (서 있는 그림이 낱장이면 달리는 그림에서)
static func shoulder_depth(class_id: String, rig: Dictionary, frames: SpriteFrames, frame_size: Vector2) -> float:
	for anim: StringName in [&"idle_down", &"run_down"]:
		var top := crown(frames.get_frame_texture(anim, 0), frame_size) if frames.has_animation(anim) else -1.0
		if top < 0.0 and anim == &"idle_down":
			top = WingSeats.top(class_id)
		if top >= 0.0:
			return shoulder(class_id, (rig.get("frames", {}) as Dictionary).get("0", {}), frame_size) - top
	return -1.0


## 목 자리가 적힌 프레임(머리를 따로 얹는 그림)의 어깨뼈 높이 (프레임 px)
static func shoulder(class_id: String, frame: Dictionary, frame_size: Vector2) -> float:
	var fixed: Dictionary = GameDB.bal("visual.wings.neck", {})
	var neck := float(fixed.get(class_id, JsonIO.vec2((frame.get("head", {}) as Dictionary).get("main"), Vector2.ZERO).y))
	return (neck if neck > 0.0 else frame_size.y * 0.6) + SHOULDER_DROP


## 그 방향으로 서 있는 그림의 어깨 높이 (프레임 px). 달리기 · 공격 그림으로 재지 않는다: 팔이나 무기를 들면 머리 꼭대기가 바뀌어 날개가 튄다
static func rest(class_id: String, rig: Dictionary, frames: SpriteFrames, indices: Dictionary, frame_size: Vector2, depth: float, dir: Vector2) -> float:
	var view := EquipPose.dir_anims(&"idle", dir)
	var anim: StringName = view["anim"] if frames.has_animation(view["anim"]) else view["alt"]
	if not frames.has_animation(anim):
		anim = &"idle"
	var top := crown(frames.get_frame_texture(anim, 0), frame_size)
	if top >= 0.0 and depth > 0.0:
		return top + depth
	return shoulder(class_id, EquipPose.frame_at(rig, indices.get(String(anim), []), 0, 0.0), frame_size)


## 어깨뼈가 목에서 잰 자리에서 벗어난 거리 (프레임 px): 보는 반대쪽으로 물러난 만큼 + 그림이 치우친 만큼, 앞 · 뒤를 볼수록 등 가운데로 내려간 만큼
static func seat_shift(class_id: String, anim: String, flip: bool, facing: Vector2) -> Vector2:
	return Vector2(lean(class_id, anim, flip) - facing.x * BACK - signf(facing.x) * SLANT * 2.0 * absf(facing.x * facing.y), SPINE_DROP * absf(facing.y))


## 용사 그림이 프레임 가운데에서 오른쪽으로 치우친 거리 (balance visual.wings.shift)
static func lean(class_id: String, anim: String, flip: bool) -> float:
	var off: Dictionary = GameDB.bal("visual.wings.shift", {})
	return float(off.get(class_id + "/" + anim, 0.0)) * (-1.0 if flip else 1.0)


## 그림 속 머리 꼭대기 (프레임 px): 시트에서 잘라 낸 여백. 여백을 모르는 낱장이면 -1
static func crown(tex: Texture2D, frame_size: Vector2) -> float:
	var part := tex as AtlasTexture
	if part == null or part.margin.size == Vector2.ZERO:
		return -1.0
	return part.margin.position.y * frame_size.y / part.get_height()


## 두 날개의 움직임과 색. 화면마다 하나씩 갖고 매 프레임 step → 재질에 적는다
class Motion extends RefCounted:
	const SIDES: Array[float] = [-1.0, 1.0]
	const TURN := 13.0
	## 몸보다 이만큼(라디안) 넘게 뒤처져 도는 동안은 두 날개 다 몸 뒤에 그린다 (몸 앞을 쓸고 지나가지 않게)
	const TURN_LAG := 0.7
	## 앞뒤가 바뀔 때 몸 위의 빛이 옅어지는 빠르기 (1초에)
	const FRONT_SPEED := 9.0
	const OPEN_SEC := 0.7
	const FLARE_SEC := 0.5
	## 용수철 (빠르기, 잦아듦): 달리기 시작 · 멈춤 / 접고 펴기, 공격하는 순간 접었다가 펼치는 힘
	const SPRING := Vector2(9.0, 0.55)
	const FOLD := Vector2(13.0, 0.34)
	const STRIKE := 3.0
	## 터지며 벌어지는 힘 · 펼쳐지는 동안 빛이 터지는 때 (펼친 정도)
	const BURST := 5.0
	const BLOOM_AT := 0.3
	## 빛줄기 끝이 따라오는 자리: 이만큼(초) 전까지의 길을 여섯 점으로 나눠 준다. 따라오는 정도 · 길어지다 멈추는 거리 (px)
	const PAST_SEC := 0.55
	const PAST_POINTS := 6
	const PAST_GAIN := 0.15
	const PAST_SOFT := 70.0
	## 서 있을 때 숨 쉬는 날갯짓의 빠르기 (라디안/초) · 달리면 걸음의 박자로 끌려 들어가는 빠르기
	const IDLE_BEAT := 1.4
	const STEP_IN := 14.0
	## 그림만 달리는 로비에서 치는 빠르기 (px/초, 전투의 달리기와 비슷하게)
	const LOBBY_PACE := 1000.0
	## 사선에서 날개가 45도보다 덜 도는 만큼 (라디안, 앞 · 뒤): 그림 속 몸도 덜 돌아 있고, 두 날개의 크기가 비슷해야 한 쌍으로 보인다 (사용자 2026-12-23)
	const EASE_TURN := Vector2(0.52, 0.48)
	var materials: Array[ShaderMaterial] = []
	## 날개마다 몸 앞에 그리나: 등이 보이면 둘 다, 옆모습은 가까운 날개만, 앞모습은 둘 다 몸 뒤
	var over: Array[bool] = [false, false]
	var facing := Vector2.DOWN
	## 지금 돌아서는 곳과 도는 쪽 (한 번 정하면 다 돌 때까지 그대로)
	var _goal := Vector2.INF
	var _spin := 1.0
	var gait := 0.0
	var _gait_speed := 0.0
	var _clock := randf() * 20.0
	## 걸음의 어디쯤인가 (달리는 그림의 0~1, 서 있으면 -1): 날갯짓을 걸음에 맞춘다
	var stride := -1.0
	var _phase := 0.0
	var _front: Array[float] = [0.0, 0.0]
	var _flow := randf() * 20.0
	var _open := 0.0
	var _held := false
	var _flare := 0.0
	var _striking := false
	var _seat := Vector2.INF
	var _at := Vector2.ZERO
	var _path: Array[Vector3] = []
	var _fold := 1.0
	var _fold_speed := 0.0

	func _init(id: String, shader: Shader) -> void:
		var row: Dictionary = GameDB.wings[id]
		for side: float in SIDES:
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("side", side)
			mat.set_shader_parameter("plumage", WingPlumage.table())
			mat.set_shader_parameter("grain", WingPlumage.grain())
			mat.set_shader_parameter("reach", float(row["reach"]) * float(GameDB.bal("visual.wings.size", 1.0)))
			mat.set_shader_parameter("tilt", deg_to_rad(float(GameDB.bal("visual.wings.tilt", 0.0))))
			for key: String in ["core", "tone", "rim"]:
				mat.set_shader_parameter(key, Color.from_string(str(row[key]), Color.WHITE))
			materials.append(mat)

	## 접어 감춘다 / 놓으면 펼쳐지며 빛이 터진다
	func hold(on: bool) -> void:
		_held = on
		_open = 0.0


	## 빛이 터지며 활짝 벌어진다 (펼쳐지는 순간 · 스킬)
	func burst() -> void:
		_flare = 1.0
		_fold_speed += BURST


	## 지금 날개가 내는 빛 (0 없음 ~ 1)
	func light() -> float:
		return minf(1.0, _open * 2.0)


	## 처음 볼 때 접힌 데서 다시 펼친다
	func unfold(dir: Vector2) -> void:
		facing = dir
		_open = 0.0

	## seat = 지금 어깨뼈의 자리 (그림 px, 아래가 +y), travel = 이번에 용사가 화면에서 옮겨 간 거리 (그림 px, 위가 +y)
	func step(delta: float, dir: Vector2, running: bool, striking: bool, strength := 1.0, seat := Vector2.ZERO, travel := Vector2.ZERO) -> void:
		_clock += delta
		var calm := minf(delta, 0.05)
		_gait_speed += (((1.0 if running else 0.0) - gait) * SPRING.x * SPRING.x - 2.0 * SPRING.y * SPRING.x * _gait_speed) * calm
		gait += _gait_speed * calm
		facing = Vector2.from_angle(facing.angle() + _turn(dir) * minf(TURN * delta, absf(angle_difference(facing.angle(), dir.angle()))))
		var pace := clampf(gait, 0.0, 1.0)
		_phase = fmod(_phase + delta * IDLE_BEAT, TAU) if stride < 0.0 else lerp_angle(_phase, stride * TAU, 1.0 - exp(-STEP_IN * delta))
		_flow += delta * lerpf(1.0, 1.9, pace)
		var before := _open
		_open = 0.0 if _held else minf(1.0, _open + delta / OPEN_SEC)
		if before < BLOOM_AT and _open >= BLOOM_AT:
			burst()
		if _seat != Vector2.INF:
			_at += (seat - _seat) * Vector2(1.0, -1.0)
		_seat = seat
		_at += travel
		_path.push_front(Vector3(_at.x, _at.y, _clock))
		while _path.size() > 2 and _path[-2].z < _clock - PAST_SEC:
			_path.pop_back()
		if striking and not _striking:
			_flare = 1.0
			_fold_speed -= STRIKE
		_striking = striking
		_flare = maxf(0.0, _flare - delta / FLARE_SEC)
		_fold_speed += ((1.0 - 0.06 * pace - _fold) * FOLD.x * FOLD.x - _fold_speed * 2.0 * FOLD.y * FOLD.x) * calm
		_fold = clampf(_fold + _fold_speed * calm, 0.75, 1.15)
		var spread := (1.0 - pow(1.0 - _open, 3.0) * 0.85) * _fold
		var yaw := atan2(absf(facing.x), absf(facing.y))
		yaw -= (EASE_TURN.y if facing.y < 0.0 else EASE_TURN.x) * sin(yaw * 2.0)
		var body := Vector2(sin(yaw) * signf(facing.x), cos(yaw) * signf(facing.y))
		var past := _past()
		var settled := absf(angle_difference(facing.angle(), dir.angle())) < TURN_LAG
		for i: int in materials.size():
			over[i] = settled and (dir.y < -0.3 or (dir.y <= 0.3 and SIDES[i] * dir.x > 0.0))
			_front[i] = move_toward(_front[i], 1.0 if over[i] else 0.0, FRONT_SPEED * delta)
			var mat := materials[i]
			mat.set_shader_parameter("clock", _clock)
			mat.set_shader_parameter("facing", body)
			mat.set_shader_parameter("flow", _flow)
			mat.set_shader_parameter("phase", _phase)
			mat.set_shader_parameter("swing", lerpf(0.07, 0.15, pace) + _flare * 0.07)
			mat.set_shader_parameter("trail", past)
			mat.set_shader_parameter("spread", spread)
			mat.set_shader_parameter("flare", _flare * Calm.light())
			mat.set_shader_parameter("front", _front[i])
			mat.set_shader_parameter("strength", strength * light())

	## 달리는 그림에서 걸음의 자리 (0~1), 달리지 않으면 -1
	static func stride_of(frames: SpriteFrames, anim: StringName, frame: int, progress: float, running: bool) -> float:
		return (frame + progress) / float(maxi(1, frames.get_frame_count(anim))) if running else -1.0

	## 도는 쪽 (+1 · -1): 가까운 쪽으로 돌되, 거의 반대로 돌아설 때는 앞모습 쪽을 지난다 → 날개가 몸 뒤에서 펼쳐진 채 반대편으로 넘어간다.
	## 돌아설 때 한 번만 정한다: 매 장면 다시 정하면 정면에서 뒤로 돌 때 정면에 붙들려, 뒷모습인데 날개가 몸 앞쪽에서 난다
	func _turn(dir: Vector2) -> float:
		if not dir.is_equal_approx(_goal):
			_goal = dir
			var gap := angle_difference(facing.angle(), dir.angle())
			_spin = signf(gap) if absf(gap) < 2.4 else 1.0 if sin(facing.angle() + PI * 0.5) >= sin(facing.angle() - PI * 0.5) else -1.0
		return _spin

	## 지금 자리에서 본, 조금씩 더 전에 있던 자리들. 멀어질수록 덜 늘어나 달려도 줄이 끝없이 길어지지 않는다
	func _past() -> PackedVector2Array:
		var out := PackedVector2Array()
		var k := 0
		for i: int in PAST_POINTS:
			var when := _clock - PAST_SEC * i / (PAST_POINTS - 1)
			while k < _path.size() - 1 and _path[k + 1].z > when:
				k += 1
			var a := _path[k]
			var b := _path[mini(k + 1, _path.size() - 1)]
			var mid := clampf(inverse_lerp(a.z, b.z, when), 0.0, 1.0) if a.z > b.z else 0.0
			var off := (Vector2(lerpf(a.x, b.x, mid), lerpf(a.y, b.y, mid)) - _at) * PAST_GAIN
			out.append(off / (1.0 + off.length() / PAST_SOFT))
		return out
