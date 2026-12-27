## 잿불룡. 전장의 발 위치는 RaidKeeper 가 정한다. 들숨과 발사 사이에는 RaidBreathRig의 관절을 따라 자세를 연결한다.
## 컷 묶음(art/sprites/raid_dragon/acts_N.png · acts.json)은 tools/art/dragon_acts.py 가 만든다. 회차를 여는 포효는 ready 컷에 recover 컷의 입 안과 아래턱만 겹친다.
## 등장 장면(RaidCinema)은 stage() 로 등장 전용 컷(entry: 급강하 · 제동 · 접지 · 날개 접기 · 일어섬 · 포효)을 직접 고르고, 끝나면 unstage() 로 묶음을 놓는다.
## 입 · 역린 · 머리 자리는 지금 보이는 컷의 값을 돌려주므로 불길과 반사광은 그대로 따라온다.
class_name RaidDragon
extends Node3D

const META := "res://art/sprites/raid_dragon/acts.json"
const SHEET := "res://art/sprites/raid_dragon/acts_%d.png"
const ENTRY_META := "res://art/sprites/raid_dragon/entry.json"
const ENTRY_SHEET := "res://art/sprites/raid_dragon/entry_%d.png"
const SKIN := preload("res://game/battle/raid_dragon.gdshader")
const BreathRig := preload("res://game/battle/raid_breath_rig.gd")
## 컷 1px 의 월드 길이 (가로, 세로)
const UNIT := Vector2(0.00854, 0.00815) * 2.78
## 두 앞발 사이의 반 너비 (컷 px)
const STANCE := 217.0 / 2.78
## 등장 원화의 발톱 중심 (발 기준점에서 한쪽까지, 컷 px). 눌린 자세와 일어선 자세는 폭이 다르다.
const IMPACT_CLAW := 122.0
const READY_CLAW := 67.0
## 웅크릴 때는 서 있던 자세에서 어깨부터 접고, 몸을 낮추면서 날개를 뒤로 당긴다.
const CLIPS := { "perch": "ready", "herald": "ready", "stalk": "ready", "coil": "ready", "inhale": "inhale",
	"breath": "breath", "stagger": "hit", "expose": "exposed", "crack": "hit", "sweep": "breath", "calm": "exposed",
	"recover": "recover", "torrent": "recover", "coil_fan": "coil_fan",
	"swipeL_up": "swipeL_up", "swipeR_up": "swipeR_up", "swipeL_down": "swipeL_down", "swipeR_down": "swipeR_down" }
const SWAP_SEC := 0.18
## 브레스 원화에서 발 기준으로 잰 바깥 날개 끝 높이. 다음 컷까지 남은 구간도 계속 움직인다.
const WING_TIPS := [421, 427, 428, 417, 400, 377, 349, 320, 290, 261, 234, 216]
## 날개를 펴거나 바닥에 내릴 때 좌우 어깨 바깥쪽의 높이 (발 기준 px).
const WING_CREST := {
	"ready": Vector2(384, 384), "recover": Vector2(424, 424), "inhale": Vector2(446, 446),
	"exposed": Vector2(101, 101), "hit": Vector2(426, 202), "stagger": Vector2(264, 156),
	"coil_fan": Vector2(206, 200),
}
const BREATH_CREST := [449, 452, 452, 445, 432, 417, 400, 382, 364, 346, 330, 320]
const CARD := Vector2i(25, 25)
## ready 컷에서 몸의 가운데 (컷 px). 다른 컷은 발 기준점이 곧 가운데다.
const BODY_X := 449.0

static var _meta := {}
static var _card: ArrayMesh

var heart := 0.0
var mouth := 0.0
var hit := 0.0
var _kick_age := 1.0
var _kick_strength := 0.0
var _kick_side := 0.0
var calm := 0.0
var look := 0.0
var brace := 0.0
var _state := "perch"
var _time := 0.0
var _age := 0.0
var _unit := UNIT
var _pull := 0.0
var _tone := Color.TRANSPARENT
var _quad := MeshInstance3D.new()
var _skin := ShaderMaterial.new()
var _clip := ""
var _since := 0.0
var _swap := 1.0
var _roar := 0.0
var _ready_axis := 0.0
var _from := Vector2.ZERO
var _from_jaw := Vector2.ZERO
var _from_chest := Vector2.ZERO
var _transition_sec := 0.0
var _progress := 1.0
var _flip := 1.0
var _cell_index := -1
var _points: Dictionary = {}
var _shoulders := Vector2.ZERO
var _launch_shoulders := Vector2.ZERO
var _fold := 0.0
var _settle := Vector3.ZERO
var _flap := 0.0
var _crest := Vector2.ZERO
var _previous_crest := Vector2.ZERO
## 등장 장면이 고른 컷. 비어 있으면 몸짓 → 컷 규칙을 따른다.
var _cut := ""
var _cut_shape := Vector4(1.0, 1.0, 1.0, 0.0)
var _cut_slide := Vector2.ZERO
var _cut_tint := Vector2.ZERO
var _pose := Vector4(1.0, 1.0, 1.0, 0.0)
var _drift := Vector4.ZERO
var _entry := {}
var _entry_sheets: Array[Texture2D] = []
## 몸 그림 세 장. 용이 사라지면 함께 놓인다 (정적으로 두면 첫 보스전 뒤 로비 · 다음 전투까지 17 MB 를 들고 있는다)
var _sheets: Array[Texture2D] = []


func _init() -> void:
	BreathRig.prepare()
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(META))
		_card = _build_card()
	for i: int in int(_meta.sheets):
		_sheets.append(load(SHEET % i) as Texture2D)
	_quad.mesh = _card
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.custom_aabb = AABB(Vector3(-11, -11, -11), Vector3.ONE * 22)
	_skin.shader = SKIN
	var call_index := int(_meta.clips.recover.first)
	var jaw_cell := _cell(_meta, _sheets, call_index)
	var atlas_scale := Vector2(jaw_cell.z / float(_meta.cell[0]), jaw_cell.w / float(_meta.cell[1]))
	_skin.set_shader_parameter("roar_sheet", _sheets[_page(_meta, call_index)])
	_skin.set_shader_parameter("past_sheet", _sheets[0])
	_skin.set_shader_parameter("roar_uv", Vector4(jaw_cell.x, jaw_cell.y, atlas_scale.x, atlas_scale.y))
	_quad.material_override = _skin
	add_child(_quad)
	_ready_axis = BODY_X - float(_meta.anchor[0])


func _ready() -> void:
	_pull = maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0)))
	advance(0.0)


## 몸짓을 바꾼다. again = 같은 몸짓이라도 처음부터 다시 시작하고 곧바로 그린다.
func act(pose: String, again := false) -> void:
	if pose != _state or again:
		_launch_shoulders = _shoulders if pose == "torrent" and _state == "recover" else Vector2.ZERO
		_state = pose
		_age = 0.0
	if again:
		advance(0.0)


func tone(phase_hue: Color) -> void:
	_tone = phase_hue


func settle(at: Vector3) -> void:
	global_position = at


func footprint() -> Vector2:
	if not visible or (not _cut.is_empty() and _cut_slide.y < 0.0):
		return Vector2.ZERO
	var half_width := STANCE
	if not _cut.is_empty():
		half_width = IMPACT_CLAW if _cut in ["impact", "fold_half", "fold_shut", "half"] else READY_CLAW
		half_width *= _cut_shape.y
	return Vector2(half_width * _unit.x, _pull)


func heart_point() -> Vector3:
	return _spot("chest")


func mouth_point() -> Vector3:
	return _spot("mouth")


func head_point() -> Vector3:
	return _spot("head")


func claw_point() -> Vector3:
	return _spot("claw") if _points.has("claw") else head_point()


func watch(world: Vector3) -> void:
	var delta := world - global_position
	look = clampf(atan2(delta.x, delta.z), -1.1, 1.1)


## 등장 컷 묶음을 읽어 둔다 (등장 장면이 시작할 때 한 번).
func prepare() -> void:
	if not _entry.is_empty():
		return
	_entry = JSON.parse_string(FileAccess.get_file_as_string(ENTRY_META))
	for i: int in int(_entry.sheets):
		_entry_sheets.append(load(ENTRY_SHEET % i) as Texture2D)


## 컷 1px 의 월드 길이와, 판을 카메라 쪽으로 당기는 거리.
func cel_metrics() -> Vector2:
	return Vector2(_unit.x, _pull)


## 등장 장면이 컷을 직접 고른다: 가로 · 세로 늘이기, 기울기, 발 기준점에서의 어긋남(컷 px), 흰 번쩍임, 어둡게.
func stage(cut: String, wide: float, tall: float, lean: float, slide: Vector2, flash: float, dim: float) -> void:
	_end_transition()
	prepare()
	if cut != _cut:
		_cut = cut
		_cell_index = -1
	_cut_shape = Vector4(1.0, wide, tall, lean)
	_cut_slide = slide
	_cut_tint = Vector2(flash, dim)


## 등장이 끝났다: 묶음을 놓고 몸짓 → 컷 규칙으로 돌아간다. 같은 자세(ready)로 서 있으므로 들어오는 움직임 없이 이어진다.
func unstage() -> void:
	if _cut == "" and _entry.is_empty():
		return
	_cut = ""
	_cell_index = -1
	_clip = "ready"
	_since = 1.0
	_swap = 1.0
	_entry = {}
	_entry_sheets.clear()
	_skin.set_shader_parameter("entry", Vector2.ZERO)
	_fold = 0.0
	act("perch", true)


func recoil_from_hit(push: Vector3, strength: float) -> void:
	if _kick_age < 0.09 and strength <= _kick_strength:
		return
	_kick_age = 0.0
	_kick_side = push.normalized().x
	_kick_strength = clampf(strength, 0.0, 1.8)


func advance(delta: float) -> void:
	_kick_age += delta
	_time += delta
	_age += delta
	_unit = UNIT
	if is_inside_tree():
		var size := get_viewport().get_visible_rect().size
		_unit *= 0.8 + 0.2 * smoothstep(1.33, 1.78, size.y / maxf(size.x, 1.0))
	if _cut != "":
		_draw_cut()
		return
	var want := _pick()
	if want != _clip:
		_from = _joint("head") if not _points.is_empty() else Vector2.INF
		_begin_transition(want, _time - delta)
		_previous_crest = _crest
		_clip = want
		_since = 0.0
		_swap = 0.0 if is_finite(_from.x) and _transition_sec == 0.0 else 1.0
	_since += delta
	_swap = minf(1.0, _swap + delta / SWAP_SEC)
	if _transition_sec > 0.0:
		_progress = smoothstep(0.0, _transition_sec, _since)
		_skin.set_shader_parameter("progress", _progress)
		if _progress >= 1.0:
			_end_transition()
	var clip: Dictionary = _meta.clips[_clip]
	_roar = smoothstep(0.0, 0.77, mouth) if _state == "herald" else 0.0
	_skin.set_shader_parameter("roar", _roar)
	_flip = -1.0 if (_state == "breath" or _state == "sweep") and look > 0.0 else 1.0
	var index := _frame(clip)
	_points = clip.frames[index] if clip.has("frames") else clip
	_show(int(clip.first) + index)
	var slide := Vector2.ZERO
	if _clip == "ready":
		slide.x -= _ready_axis
	var rest := maxf(0.0, _since - SWAP_SEC)
	var bounce := 1.0 + 0.022 * exp(-7.0 * rest) * sin(20.0 * rest)
	var tuck := 0.0
	if _state == "coil":
		tuck = smoothstep(0.0, 0.28, _age) * (1.0 - smoothstep(0.31, 0.55, _age))
		bounce *= 1.0 - 0.17 * tuck
	_fold = move_toward(_fold, tuck, delta * 5.5)
	_skin.set_shader_parameter("fold", _fold)
	if _state in ["breath", "sweep", "torrent"]:
		bounce *= 1.0 - 0.064 * sin(PI * smoothstep(0.0, 0.53, _age)) + 0.018 * sin(_age * 12.0)
	elif _state.ends_with("_up"):
		bounce *= 1.0 + 0.055 * smoothstep(0.0, 0.69, _age)
	var still := int(clip.count) == 1
	_skin.set_shader_parameter("frame", Vector4(_unit.x, _unit.y, _time, _pull))
	_pose = Vector4(_flip, 1.0 + (1.0 - bounce) * 0.42, bounce, 0.035 * look if still else 0.0)
	_drift = Vector4(slide.x, slide.y, 4.0 if still else 0.0, 5.0 if still else 0.0)
	_shoulders = Vector2(0.0, 20.0 * tuck)
	_settle = Vector3.ZERO
	_flap = 0.0
	if _clip == "breath" and int(clip.count) == WING_TIPS.size():
		var cursor := _frame_cursor(clip)
		var next := _ping(int(cursor) + 1, WING_TIPS.size())
		_flap = (WING_TIPS[index] - WING_TIPS[next]) * fposmod(cursor, 1.0)
	if _state == "inhale":
		_shoulders.y += 36.0 * brace
		_pose.z -= 0.081 * brace
		_settle = Vector3(0.0, 36.0, -0.081) * brace
	elif _state == "recover" and mouth > 0.55:
		var thrust := smoothstep(0.02, 0.21, _age)
		_shoulders += Vector2(49.0 * look, 39.0) * thrust
	elif _state == "torrent":
		_shoulders += _launch_shoulders * (1.0 - smoothstep(0.03, 0.43, _age))
	if _state == "sweep":
		var turn := smoothstep(0.16,1.10,absf(look))
		var force := smoothstep(0.0,0.21,_age)
		_shoulders += Vector2(_flip * (30.0-68.0*turn), -9.0+12.0*sin(PI*turn)) * force
	if _state in ["sweep","breath","torrent"]:
		var at := _age - RaidKeeper.TURN_LEAD
		var drive := smoothstep(-0.14,0.035,at) - smoothstep(0.035,0.18,at)
		var recoil := smoothstep(0.04,0.14,at) - smoothstep(0.14,0.26,at)
		var thrust := Vector2(look*11.0,12.0)*(drive-0.65*recoil)
		_shoulders += thrust
		_settle += Vector3(thrust.x,thrust.y,0.0)
	if _kick_age < 0.29 and _state in ["expose", "recover", "stagger"]:
		var press := smoothstep(0.0, 0.058, _kick_age) - smoothstep(0.058, 0.183, _kick_age)
		var rebound := smoothstep(0.13, 0.20, _kick_age) - smoothstep(0.20, 0.29, _kick_age)
		var push := Vector2(_kick_side * 11.0, -7.8) * (press - rebound * 0.24) * _kick_strength
		_shoulders += push
		_settle += Vector3(push.x, push.y, 0.0)
	if _progress >= 1.0:
		_arrive()
	_skin.set_shader_parameter("settle", _settle)
	_swing_wings(index, bounce)
	_skin.set_shader_parameter("shape", _pose)
	_skin.set_shader_parameter("shoulders", _shoulders)
	_skin.set_shader_parameter("drift", _drift)
	var chest: Array = _points.chest
	var jaw: Array = _points.mouth
	_skin.set_shader_parameter("spots", Vector4(float(chest[0]), float(chest[1]), float(jaw[0]), float(jaw[1])))
	_skin.set_shader_parameter("phase", _tone)
	_skin.set_shader_parameter("pulse", Vector4(heart, mouth, hit, calm))


## 등장 컷 한 장을 장면이 정한 모양으로 그린다. 숨 · 날개 떨림은 판의 정점에서 조금만.
func _draw_cut() -> void:
	var clip: Dictionary = _entry.clips[_cut]
	var index := int(clip.first)
	if _cell_index != index:
		_cell_index = index
		_place(_entry, _entry_sheets, index)
	var chest: Array = clip.chest
	var jaw: Array = clip.mouth
	_skin.set_shader_parameter("roar", 0.0)
	_skin.set_shader_parameter("fold", 0.0)
	_skin.set_shader_parameter("settle", Vector3.ZERO)
	_skin.set_shader_parameter("flap", Vector4.ZERO)
	_skin.set_shader_parameter("frame", Vector4(_unit.x, _unit.y, _time, _pull))
	_skin.set_shader_parameter("shape", _cut_shape)
	_skin.set_shader_parameter("shoulders", Vector2.ZERO)
	_skin.set_shader_parameter("drift", Vector4(_cut_slide.x, _cut_slide.y, 1.5, 3.0))
	_skin.set_shader_parameter("spots", Vector4(float(chest[0]), float(chest[1]), float(jaw[0]), float(jaw[1])))
	_skin.set_shader_parameter("phase", _tone)
	_skin.set_shader_parameter("pulse", Vector4(0.0, 0.0, 0.0, 0.0))
	_skin.set_shader_parameter("entry", _cut_tint)


func _begin_transition(want: String, at: float) -> void:
	var right := _flip < 0.0 if _clip == "breath" else look > 0.0
	var rig := BreathRig.transition(_clip, want, right)
	if rig == null or _cell_index < 0:
		_end_transition()
		return
	_from_jaw = _joint("mouth")
	_from_chest = _joint("chest")
	_skin.set_shader_parameter("past_sheet", _sheets[_page(_meta, _cell_index)])
	for key: String in ["shape", "drift", "cell", "clip", "flap", "settle", "shoulders", "spots"]:
		_skin.set_shader_parameter("past_" + key, _skin.get_shader_parameter(key))
	_skin.set_shader_parameter("past_motion", Vector2(at, _fold))
	_quad.mesh = rig
	_transition_sec = 0.15 if _clip == "ready" or want == "ready" else 0.21
	if want == "breath":
		_transition_sec = 0.24
	elif _clip == "breath":
		_transition_sec = 0.23
	elif want == "hit":
		_transition_sec = 0.14
	elif want == "stagger":
		_transition_sec = 0.17
	_progress = 0.0


func _end_transition() -> void:
	if _transition_sec <= 0.0:
		return
	_quad.mesh = _card
	_transition_sec = 0.0
	_progress = 1.0
	_skin.set_shader_parameter("progress", 1.0)


func _joint(key: String) -> Vector2:
	var joint := _posed(key)
	if _progress >= 1.0:
		return joint
	var prior := _from_jaw if key == "mouth" else (_from_chest if key == "chest" else _from)
	return prior.lerp(joint, _progress) + Vector2.UP * (28.0 * _progress * (1.0 - _progress))


func _swing_wings(index: int, bounce: float) -> void:
	_crest = WING_CREST.get(_clip, Vector2.ZERO)
	if _clip == "breath" and index < BREATH_CREST.size():
		_crest = Vector2.ONE * float(BREATH_CREST[index])
	_crest *= bounce
	var follow := Vector2.ZERO
	if _progress >= 1.0 and _swap < 1.0 and _previous_crest != Vector2.ZERO and _crest != Vector2.ZERO:
		var diff := (_crest - _previous_crest).clamp(Vector2(-98, -98), Vector2(129, 129))
		follow = diff * (1.0 - smoothstep(0.0, 1.0, _swap))
		_crest -= follow
	var root := 36.0 if _clip == "ready" or _clip == "recover" else 109.0
	_skin.set_shader_parameter("flap", Vector4(follow.x, follow.y, _flap, root))


## 이전 자세의 실제 머리 위치로부터 새 자세로 이어진다. 큰 높이 차는 다리와 목에 나눠 발을 고정한다.
func _arrive() -> void:
	if _swap >= 1.0:
		return
	var remain := 1.0 - smoothstep(0.0, 1.0, _swap)
	var head := _posed("head")
	var target := head.lerp(_from, remain)
	var stretch := clampf((head.y - target.y) * 0.0028, -0.12, 0.085)
	_pose.z += stretch
	var shift := (target - _posed("head")).clamp(Vector2(-34, -27), Vector2(34, 22))
	_shoulders += shift
	_settle += Vector3(shift.x, shift.y, stretch)


## 비틀거림은 맞은 자세에서 시작한다.
func _pick() -> String:
	match _state:
		"stagger":
			return "hit" if _age < 0.2 else "stagger"
	return CLIPS.get(_state, "ready")


## 짧아진 단일 분사에도 한 번의 온전한 날갯짓이 발사와 회수 사이에 들어간다.
func _frame_cursor(clip: Dictionary) -> float:
	if _state == "breath":
		var duration := RaidKeeper.TURN_LEAD + RaidKeeper.BREATH_LEAD + RaidKeeper.BREATH_TAIL
		return _since * (2.0 * (int(clip.count)-1)) / duration
	return _since * float(clip.fps)


func _frame(clip: Dictionary) -> int:
	var count := int(clip.count)
	if count <= 1:
		return 0
	var at := int(_frame_cursor(clip))
	if _clip == "inhale":
		return _ping(at, mini(count, 5))
	if str(clip.loop) == "ping":
		return _ping(at, count)
	return mini(at, count - 1)


static func _ping(at: int, count: int) -> int:
	var lap := at % (2 * count - 2)
	return lap if lap < count else 2 * count - 2 - lap


func _show(index: int) -> void:
	if _cell_index == index:
		return
	_cell_index = index
	_place(_meta, _sheets, index)


func _place(meta: Dictionary, pages: Array[Texture2D], index: int) -> void:
	var r: Array = meta.rects[index]
	var full := pages[int(r[0])].get_size()
	_skin.set_shader_parameter("sheet", pages[int(r[0])])
	_skin.set_shader_parameter("cell", _cell(meta, pages, index))
	_skin.set_shader_parameter("clip", Vector4(float(r[1]) / full.x, float(r[2]) / full.y, float(r[1] + r[3]) / full.x, float(r[2] + r[4]) / full.y))


## 컷이 든 묶음 번호. 묶음은 컷의 빈 여백을 잘라 붙인 것이다 (tools/art/pack_sheets.py): rects[컷] = [묶음, x, y, 너비, 높이, 칸 안에서의 x, y]
static func _page(meta: Dictionary, index: int) -> int:
	return int(meta.rects[index][0])


## 자르기 전 칸이 묶음에서 놓였을 자리 (시작 uv, 크기 uv). 잘린 밖은 셰이더가 clip 으로 가린다
static func _cell(meta: Dictionary, pages: Array[Texture2D], index: int) -> Vector4:
	var r: Array = meta.rects[index]
	var full := pages[int(r[0])].get_size()
	return Vector4(float(r[1] - r[5]) / full.x, float(r[2] - r[6]) / full.y, float(meta.cell[0]) / full.x, float(meta.cell[1]) / full.y)


## 지금 보이는 컷에서 한 점의 자리 (발 기준점에서의 컷 px, 아래 +).
func _px(key: String) -> Vector2:
	if _cut != "":
		var spot: Array = _entry.clips[_cut][key]
		return Vector2(float(spot[0]) * _cut_shape.y, float(spot[1]) * _cut_shape.z) + _cut_slide
	var p: Array = _points[key]
	var axis := _ready_axis if _clip == "ready" else 0.0
	return Vector2((float(p[0]) - axis) * _flip, float(p[1]))


## 전투 컷 전환 중에도 불씨가 입에서 출발하도록 셰이더와 같은 순서로 뼈 위치를 구한다.
func _posed(key: String) -> Vector2:
	var clip := _points
	var p := Vector2(clip[key][0], clip[key][1])
	var upper := smoothstep(0.0, 87.0, -p.y) * (1.0 - smoothstep(305.0, 470.0, -p.y))
	var sail := smoothstep(98.0, 202.0, absf(p.x)) * smoothstep(75.0, 203.0, -p.y)
	var tip := smoothstep(143.0, 378.0, absf(p.x)) * smoothstep(58.0, 198.0, -p.y)
	var isolate := Vector2(_settle.x, _settle.y) * upper + Vector2.DOWN * p.y * _settle.z
	var up := clampf(-p.y / 440.0, 0.0, 1.0)
	var wing := clampf(absf(p.x) / 420.0, 0.0, 1.0)
	p.y -= _drift.z * sin(_time * 3.4) * pow(up, 1.3)
	p.y += _drift.w * sin(_time * 5.6 - wing * 3.4) * pow(wing, 1.6)
	if _roar > 0.0:
		var dx := p.x - float(clip.chest[0])
		var neck := (1.0 - smoothstep(49.0, 122.0, absf(dx))) * smoothstep(94.0, 172.0, -p.y)
		p.y += _roar * ((24.0 if key == "mouth" else 0.0) - 15.0 * neck)
	p.x -= _pose.w * p.y
	return Vector2(p.x * _pose.x * _pose.y + _drift.x, p.y * _pose.z + _drift.y) + _shoulders * upper - isolate * sail + Vector2.DOWN * _flap * tip


func _spot(key: String) -> Vector3:
	var p := _px(key) if _cut != "" else _joint(key)
	var camera := get_viewport().get_camera_3d()
	var at := global_position
	var view := Basis.IDENTITY
	if camera != null:
		view = camera.global_basis
		at += at.direction_to(camera.global_position) * _pull
	return at + view.x * p.x * _unit.x - view.y * p.y * _unit.y


## 발 기준점이 원점인 판. 숨과 날개 떨림이 부드럽게 휘도록 칸을 나눈다.
static func _build_card() -> ArrayMesh:
	var size := Vector2(float(_meta.cell[0]), float(_meta.cell[1]))
	var anchor := Vector2(float(_meta.anchor[0]), float(_meta.anchor[1]))
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for y: int in CARD.y:
		for x: int in CARD.x:
			var uv := Vector2(float(x) / (CARD.x - 1), float(y) / (CARD.y - 1))
			points.append(Vector3(uv.x * size.x - anchor.x, uv.y * size.y - anchor.y, 0.0))
			uvs.append(uv)
			if x < CARD.x - 1 and y < CARD.y - 1:
				var a := y * CARD.x + x
				var b := a + CARD.x
				indices.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
