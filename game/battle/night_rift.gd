## 시공의 틈 하나의 모습 (NightWatch 가 세운다, docs/DESIGN_ENDLESS.md 「틈의 연출」).
##   갈라짐(build): 땅에서 하늘로 큰 금이 치솟고, 부딪힌 자리에서 살과 조각이 번진다 (조각마다 뒤의 전장이 어긋나 보이고 너머의 시대가 언뜻 비친다). 돌이 떠오르고 공기가 빨려 든다. 안에서 두 번 쿵쿵 밀어낸다(strained) → 열림(open): 가운데가 먼저 뚫려 위아래로 찢어지고, 조각이 튕겨 나갔다 둘레에 멈춘다. 너머로 다른 시대가 비치며 그 시대의 숨이 불어 나온다. 둘레의 땅도 그 시대의 땅으로 바뀌며, 시간이 갈수록 넓어진다
##   → 문지기의 그림자가 길을 걸어 나온다(walk_out) → 싸우는 동안 틈은 가만히 떠 있다 (문지기가 맞는다고 뒤의 틈이 흔들리면 앞뒤가 안 맞는다) → 닫힘(collapse): 흩어진 조각이 모두 떠올랐다가 소용돌이치며 한 점으로 빨려 들어 터지고, 번졌던 땅이 도로 빨려 들어가고, 빛은 용사에게 날아간다. 놓치면 부서져 내린다
## 규칙은 모른다. 시간은 _process 로 흐르고 스스로 사라진다. 손에 닿는 순간(cracked · strained · slammed)은 신호로 알린다.
extends Node3D

## 금이 한 번 더 뻗었다 (몇째 몫 0 ~ 1) · 안에서 밀어냈다 · 조각이 맞물렸다
signal cracked(share: float)
signal strained
## 문지기가 길을 한 발 내디뎠다 (near = 다가온 몫)
signal trod(near: float)
signal slammed(sealed: bool)

const VIEW := preload("res://game/battle/rift_view.gdshader")
const WALKER := preload("res://game/battle/rift_walker.gdshader")
const CRACK := preload("res://game/battle/rift_crack.gdshader")
const PANE := preload("res://game/battle/rift_pane.gdshader")
const STONE := preload("res://game/battle/rift_stones.gdshader")
const STONE_ART := preload("res://art/fx/rift_stones.png")
const PANE_CLEAR := preload("res://game/battle/rift_pane_clear.gdshader")
const VEINS_ART := preload("res://art/fx/rift_veins.png")
const CRACK_ART := preload("res://art/fx/rift_cracks.png")
const SCAR := preload("res://game/battle/rift_scar.gdshader")
const BREATH := preload("res://game/battle/rift_breath.gdshader")
const GROUND := preload("res://game/battle/rift_ground.gdshader")
const GROUND_ART := preload("res://art/fx/rift_grounds.png")
const WORLDS := preload("res://art/fx/rift_worlds.png")
const SCAR_ART := preload("res://art/fx/rift_scar.png")
const GLASS := preload("res://game/battle/rift_glass.gd")
const PATCH := preload("res://game/battle/ground_patch.gd")
const SIZE := Vector2(6.1, 7.2)
const FOOT := 0.47
## 금이 간 유리판의 한 변 · 땅 아래로 내려간 몫(칸) — gen_rift.py 의 BOARD · FOOT
const CRACK_SIZE := 8.8
const CRACK_FOOT := 0.4
const MOTES := 84
const SCAR_WIDTH := 10.4
## 번져 나오는 땅의 폭(칸), 열리자마자 · 시간이 다할 때까지 더 번지는 몫
const GROUND_WIDTH := 16.0
const SPREAD := Vector2(0.55, 0.36)
## 풀 · 나무(0)를 그린 다음, 용사 · 필살기 앞. 앞에 선 나무는 깊이로 틈을 가린다
const FRONT := 1
const OPEN_SEC := 0.95
## 금이 뻗는 횟수, 그 일이 끝나는 때(갈라짐의 몫), 열리기 몇 초 전에 안에서 밀어내나
const CRACKS := 7
const CRACKED := 0.88
## 첫 벼락이 하늘까지 닿는 몫(rift_cracks.png 의 큰 금) · 그 초
const STRIKE := 0.31
const STRIKE_SEC := 0.16
const HEARTBEATS: Array[float] = [0.66, 0.30]
## 구멍이 처음 뚫리는 높이(칸) — rift_hole.gdshaderinc 의 HEART
const HEART := SIZE.y * (FOOT - 0.04)
## 닫을 때: 조각이 날아와 맞물리기까지 · 맞물린 유리가 빛으로 스러지기까지 · 땅의 상처가 흐려지기까지
const SLAM_SEC := 0.80
const SHINE_SEC := 0.5
const FADE_SEC := 3.0
## 맞물린 뒤 빛이 용사에게 닿기까지 (NightWatch.REWARD_LAG 와 같은 때)
const SEND_SEC := 0.75
const WAVE_SEC := 0.9
## 맞물린 유리의 금이 바깥에서 안으로, 하늘에서 땅으로 아물기까지
const HEAL_SEC := 0.55
## 다가오는 발소리가 나는 자리 (온 길의 몫). 마지막 한 발은 문턱을 넘는 소리(rift_guarded)
const FOOTFALLS: Array[float] = [0.26, 0.51, 0.76]
## 낮게 들린 바위의 수
const STONES := 7
## 터져 나온 유리 조각이 모두 흩어지기까지
const SHATTER_SEC := 0.80
## 닫힐 때 흩어진 조각을 터진 지 몇 초 뒤의 자리에서부터 되감나 (거의 다 스러진 때라 툭 나타나지 않는다)
const GATHER_FROM := 0.52
## 문턱에 선 문지기보다 이만큼(칸) 뒤에 선다: 같은 자리에 겹쳐 서면 서로 뚫고 보인다
const BEHIND := 0.45
## 문턱을 넘는 문지기를 그리는 판의 한 변(칸)
const WALKER_SIZE := 9.0
## 남은 시간이 이 몫보다 적으면 가장자리가 떨기 시작한다
const URGENT := 0.35

enum Stage { CRACKING, OPEN, SHUT }

var _stage := Stage.CRACKING
var _pane: ShaderMaterial
var _web: ShaderMaterial
var _pane_piece: MeshInstance3D
var _web_piece: MeshInstance3D
var _sheet: ShaderMaterial
var _sheet_piece: MeshInstance3D
var _guest: ShaderMaterial
var _guest_piece: MeshInstance3D
var _floor: ShaderMaterial
var _air: ShaderMaterial
var _land: ShaderMaterial
var _t := 0.0
var _lead := 1.0
var _burst := 0.0
var _wave := 0.0
var _rush := 0.0
var _heat := 0.0
var _left := 1.0
var _grown := 0.0
var _home: Node3D
var _sealed := false
var _struck := false
var _formed := 0
var _beats := 0
var _swell := 0.0
## 방금 금이 간 번쩍임
var _pulse := 0.0
var _walk_sec := 0.0
var _walk := 0.0
var _rocks: Array[ShaderMaterial] = []
var _steps: Array[Dictionary] = []
var _trod := 0
## 지금 내딛는 걸음 (몇째 그림): 몸으로 바뀔 때 그대로 이어 간다
var pace := 0


func build(layout: MapLayout, gate: String, world: Dictionary, lead: float) -> void:
	name = "Rift_" + gate
	_lead = maxf(0.1, lead)
	var at := layout.gate_position(gate)
	var salt := float(gate.hash() % 71)
	var rng := RandomNumberGenerator.new()
	rng.seed = gate.hash()
	position = Vector3(at.x, layout.ground_height_at(at), at.y)
	_pane = _paint(VIEW, world, FRONT)
	_web = _paint(CRACK, world, FRONT)
	_sheet = _paint(PANE, world, FRONT + 1)
	_guest = _paint(WALKER, world, FRONT + 2)
	_floor = _paint(SCAR, world, -9)
	_air = _paint(BREATH, world, FRONT + 2)
	_land = _paint(GROUND, world, -10)
	for soil: ShaderMaterial in [_land, _floor]:
		soil.set_shader_parameter("grounds", GROUND_ART)
		soil.set_shader_parameter("view", float(world["view"]))
	_floor.set_shader_parameter("share", SCAR_WIDTH / GROUND_WIDTH)
	for sheet: ShaderMaterial in [_pane, _web, _sheet]:
		sheet.set_shader_parameter("worlds", WORLDS)
		sheet.set_shader_parameter("views", float(WORLDS.get_width()) / WORLDS.get_height() * 1.5)
		sheet.set_shader_parameter("view", float(world["view"]))
		sheet.set_shader_parameter("pane", SIZE)
		sheet.set_shader_parameter("middle", SIZE.y * FOOT)
	_web.set_shader_parameter("cracks", CRACK_ART)
	_sheet.set_shader_parameter("cracks", CRACK_ART)
	_web.set_shader_parameter("board", CRACK_SIZE)
	_web.set_shader_parameter("foot", CRACK_FOOT)
	_pane.set_shader_parameter("seed", salt)
	_floor.set_shader_parameter("seed", salt)
	_floor.set_shader_parameter("scar", SCAR_ART)
	_floor.set_shader_parameter("veins", VEINS_ART)
	for back: ShaderMaterial in [_pane, _web, _sheet]:
		back.set_shader_parameter("pull", float(back.get_shader_parameter("pull")) - BEHIND)
	var look: Dictionary = (GameDB.bal("endless.rift.breath", {}) as Dictionary).get(world["id"], {})
	for key: String in look:
		_air.set_shader_parameter(key, float(look[key]))
	var quad := QuadMesh.new()
	quad.size = SIZE
	quad.center_offset.y = SIZE.y * FOOT
	_pane_piece = _hang(quad, _pane)
	var web := QuadMesh.new()
	web.size = Vector2.ONE * CRACK_SIZE
	web.center_offset.y = CRACK_SIZE * 0.5 - CRACK_FOOT
	_web_piece = _hang(web, _web)
	_web_piece.sorting_offset = 0.5
	_sheet_piece = _hang(GLASS.panes(), _sheet)
	_sheet_piece.sorting_offset = 1.0
	var guest := QuadMesh.new()
	guest.size = Vector2.ONE * WALKER_SIZE
	guest.center_offset.y = WALKER_SIZE * 0.5 - 1.5
	_guest_piece = _hang(guest, _guest)
	_guest_piece.visible = false
	for front: bool in [false, true]:
		var rocks := _paint(STONE, world, FRONT if front else 0)
		rocks.set_shader_parameter("stones", STONE_ART)
		rocks.set_shader_parameter("grounds", GROUND_ART)
		rocks.set_shader_parameter("view", float(world["view"]))
		_hang(_stone_mesh(layout, at, rng, front), rocks)
		_rocks.append(rocks)
	_hang(_mote_mesh(rng), _air)
	for patch: MeshInstance3D in [PATCH.square(layout, at, GROUND_WIDTH, _land, PATCH.LIFT), PATCH.square(layout, at, SCAR_WIDTH, _floor, PATCH.LIFT)]:
		patch.position -= position
		add_child(patch)
	_show()


func open() -> void:
	_stage = Stage.OPEN
	_t = 0.0
	_burst = 1.0
	_wave = 1.0
	_rush = 1.0


## 문지기의 그림자가 sec 초 동안 길을 걸어 나온다. 문턱에 닿을 때의 키 · 발 자리 · 색이 진짜 문지기(Monster)와 같아 몸으로 이어진다.
## data = SpriteVisual.frames_of, tall = 문지기의 키(칸), tone = 문지기가 물든 색
func walk_out(data: Dictionary, sec: float, tall: float, tone: Color) -> void:
	_walk_sec = maxf(0.1, sec)
	_walk = 0.0
	_trod = 0
	_steps.clear()
	for sheet: ShaderMaterial in [_pane, _guest]:
		sheet.set_shader_parameter("walker_tone", tone)
	var frames := data["frames"] as SpriteFrames
	var px := tall / float(data["content_h"])
	var rest := float(data["frame_h"]) * 0.5 - float(data["foot"]) * float(data["scale"])
	for anim: StringName in [&"walk_down", &"walk", &"idle"]:
		if not frames.has_animation(anim):
			continue
		for i: int in frames.get_frame_count(anim):
			var cut := SpriteVisual.cut_of(frames.get_frame_texture(anim, i))
			var cell: Vector4 = cut["cell"]
			var full := (cut["sheet"] as Texture2D).get_size()
			var middle: Vector2 = cut["middle"]
			cut["box"] = Vector4(middle.x, rest + middle.y, cell.z * full.x, cell.w * full.y) * px
			_steps.append(cut)
		break


## 문지기가 문턱을 넘었다: 그림자가 그대로 몸이 된다. 발밑의 땅만 울린다
func arrived() -> void:
	_leave()
	_burst = maxf(_burst, 0.2)
	_wave = 0.8


## 틈 속의 그림자를 거둔다
func _leave() -> void:
	_walk_sec = 0.0
	_walk = 0.0
	_pane.set_shader_parameter("walk", 0.0)
	_guest_piece.visible = false


## left = 남은 시간의 몫 (1 → 0)
func burn(left: float) -> void:
	_left = left
	_floor.set_shader_parameter("left", left)
	_heat = smoothstep(URGENT, 0.0, left)


## sealed = 문지기를 쓰러뜨려 닫았다 (조각이 되돌아와 맞물린다), 아니면 부서져 내린다. home = 빛이 날아갈 용사
func collapse(sealed: bool, home: Node3D = null) -> void:
	_home = home
	_stage = Stage.SHUT
	_sealed = sealed
	_struck = false
	_t = 0.0
	_leave()
	_heat = 0.0
	if sealed:
		_burst = 0.55
		return
	_slam()


func _slam() -> void:
	_struck = true
	_burst = 1.0
	_wave = 1.0 if _sealed else 0.6
	slammed.emit(_sealed)


func _process(delta: float) -> void:
	_t += delta
	_burst = maxf(0.0, _burst - delta * 2.0)
	_wave = maxf(0.0, _wave - delta / WAVE_SEC)
	_swell = maxf(0.0, _swell - delta * (0.8 + 3.0 * _swell))
	_pulse = maxf(0.0, _pulse - delta * (0.8 + 4.5 * _pulse))
	_rush = maxf(0.0, _rush - delta * (0.25 + 1.6 * _rush))
	if _stage == Stage.SHUT and _t >= FADE_SEC + SLAM_SEC:
		queue_free()
		return
	_show()


## 처음일수록 빠르게: 벼락이 꽂힌 기세로 번진다
## 툭 끊겨 뻗은 다음에도 멈추지 않고 조금씩 기어간다
## 첫 금은 하늘까지 단숨에 (STRIKE), 나머지는 쉬지 않고 번진다
## 마지막에는 빠지지 않고 터질 때까지 차오른다
## 땅의 빛이 붉어지는 것은 시간이 다해 갈 때뿐이다 (갈라지는 동안에도 섞으면 그 시대의 빛깔이 허옇게 뜬다)
func _show() -> void:
	var spread := 0.0
	var crack := 1.0
	var reach := 0.0
	var fade := 1.0
	var glow := 1.0
	var blow := 0.0
	var ball := 0.0
	var send := 0.0
	var suck := 0.0
	var web := 1.0
	var flown := 0.0
	var tense := 0.0
	var rise := 1.0
	var grow := _grown
	var stay := 1.0
	match _stage:
		Stage.CRACKING:
			var k := clampf(_t / _lead, 0.0, 1.0)
			crack = 0.12 + 0.88 * k * k
			var grown := pow(clampf(k / CRACKED, 0.0, 1.0), 0.78) * CRACKS
			var part := fposmod(grown, 1.0)
			var steps := floorf(grown) + 0.55 * smoothstep(0.0, 0.20, part) + 0.45 * part
			reach = STRIKE * smoothstep(0.0, STRIKE_SEC, _t) + (1.0 - STRIKE) * maxf(0.0, steps - 0.15) / (CRACKS - 0.15)
			tense = k * k
			rise = 0.55 * smoothstep(0.35, 1.0, k)
			grow = 0.16 * k * k
			_grown = grow
			glow = smoothstep(0.0, 0.2, k)
			_heat = 0.7 * smoothstep(0.55, 1.0, k)
			blow = 0.75 * smoothstep(0.15, 0.7, k)
			suck = 1.0
			var now := clampi(floori(grown), 0, CRACKS)
			if now > _formed:
				_formed = now
				_pulse = 1.0
				if now == 1:
					_burst = 0.6
					_wave = 0.6
				cracked.emit(float(now) / CRACKS)
			if _beats < HEARTBEATS.size() and _lead - _t <= HEARTBEATS[_beats]:
				_beats += 1
				_swell = 0.75
				strained.emit()
			_swell = maxf(_swell, 1.25 * smoothstep(HEARTBEATS[-1] + 0.05, 0.0, _lead - _t))
		Stage.OPEN:
			var k := clampf(_t / OPEN_SEC, 0.0, 1.0)
			spread = k
			reach = 1.0
			flown = _t + 0.001
			tense = maxf(lerpf(1.0, 0.12, smoothstep(0.0, 0.5, _t)), _heat)
			rise = 0.55 + 0.45 * smoothstep(0.0, 0.7, _t)
			blow = smoothstep(0.0, 0.25, _t) * (1.0 + 1.2 * _burst)
			grow = 0.16 + (SPREAD.x - 0.16) * (1.0 - pow(1.0 - clampf(_t / 1.3, 0.0, 1.0), 3.0)) + SPREAD.y * (1.0 - _left)
			_grown = grow
			if _walk_sec > 0.0:
				_walk = minf(1.0, _walk + get_process_delta_time() / _walk_sec)
				_step_walker()
		Stage.SHUT:
			var after := _t - SLAM_SEC if _sealed else _t
			if _sealed and not _struck and after >= 0.0:
				_slam()
			if _sealed:
				var k := clampf(_t / SLAM_SEC, 0.0, 1.0)
				flown = GATHER_FROM * (1.0 - smoothstep(0.0, 1.0, k))
				tense = 1.0 - smoothstep(0.0, 0.2, after)
				spread = 1.0 - smoothstep(0.30, 1.0, k)
				reach = 1.0 - smoothstep(0.04, HEAL_SEC, after)
				web = 1.0 if reach > 0.0 else 0.0
				suck = 1.0
				blow = 1.0 - k
				ball = 0.9 * smoothstep(0.45, 1.0, k) + 0.7 * smoothstep(0.0, 0.05, after)
				ball *= 1.0 - smoothstep(0.03, 0.30, after)
				grow = _grown * (1.0 - smoothstep(0.0, SLAM_SEC + 0.12, _t))
				rise = 1.0 - smoothstep(-0.15, 0.25, after)
				send = clampf(after / SEND_SEC, 0.0, 1.0)
			else:
				spread = 1.0 - smoothstep(0.0, 0.5, _t)
				reach = 1.0
				flown = _t + 0.001
				web = 1.0 if _t < SHATTER_SEC else 0.0
				blow = 1.0 - smoothstep(0.0, 0.4, _t)
				rise = 1.0 - smoothstep(0.0, 0.4, _t)
				stay = 1.0 - smoothstep(FADE_SEC * 0.5, FADE_SEC, _t)
			fade = 1.0 - smoothstep(0.08, SHINE_SEC if _sealed else 0.55, after)
			glow = 1.0 - smoothstep(0.0, 0.7 if _sealed else 1.4, after)
			_floor.set_shader_parameter("fade", 1.0 - smoothstep(FADE_SEC * 0.45, FADE_SEC, after))
	var light := Calm.light()
	_pane.set_shader_parameter("spread", spread)
	_pane_piece.visible = spread > 0.0 or ball > 0.0
	_web_piece.visible = web > 0.5 and flown < 0.30
	_sheet_piece.visible = web > 0.5
	for glass: ShaderMaterial in [_web, _sheet]:
		glass.set_shader_parameter("flown", flown)
		glass.set_shader_parameter("reach", reach * 1.05)
		glass.set_shader_parameter("swell", _swell)
		glass.set_shader_parameter("pulse", maxf(_pulse, _burst))
	_sheet.set_shader_parameter("tense", tense)
	_sheet.set_shader_parameter("hold", 0.0 if _stage == Stage.SHUT and not _sealed else 1.0)
	var clear := RenderScale.light or _stage == Stage.OPEN and _t > SHATTER_SEC
	if clear != (_sheet.shader == PANE_CLEAR):
		_sheet.shader = PANE_CLEAR if clear else PANE
	_web.set_shader_parameter("spread", spread)
	_web.set_shader_parameter("light", light)
	_pane.set_shader_parameter("burst", _burst * light)
	_pane.set_shader_parameter("rush", _rush)
	_pane.set_shader_parameter("heat", _heat)
	_pane.set_shader_parameter("fade", fade)
	_pane.set_shader_parameter("ball", ball * light)
	_land.set_shader_parameter("grow", grow)
	_floor.set_shader_parameter("grow", grow)
	_land.set_shader_parameter("burst", _burst * light)
	_land.set_shader_parameter("heat", _heat)
	_land.set_shader_parameter("fade", stay)
	_floor.set_shader_parameter("crack", crack)
	_floor.set_shader_parameter("glow", glow)
	_floor.set_shader_parameter("heat", _heat if _stage == Stage.OPEN else 0.0)
	_floor.set_shader_parameter("wave", _wave)
	_floor.set_shader_parameter("burst", _burst * light)
	for rocks: ShaderMaterial in _rocks:
		rocks.set_shader_parameter("rise", rise)
		rocks.set_shader_parameter("grow", grow)
		rocks.set_shader_parameter("glow", glow)
	_air.set_shader_parameter("blow", blow)
	_air.set_shader_parameter("send", send if _home != null else 0.0)
	if send > 0.0 and is_instance_valid(_home):
		_air.set_shader_parameter("home", _home.global_position + Vector3.UP * 0.9 - global_position)
	_air.set_shader_parameter("gather", suck)


## 그림자의 걸음: 가까울수록 발이 느리고 무겁다
func _step_walker() -> void:
	if _steps.is_empty():
		return
	pace = int(_t * 7.0) % _steps.size()
	var cut := _steps[pace]
	_guest_piece.visible = _walk > 0.5
	if _trod < FOOTFALLS.size() and _walk >= FOOTFALLS[_trod]:
		_trod += 1
		trod.emit(_walk)
	for sheet: ShaderMaterial in [_pane, _guest]:
		sheet.set_shader_parameter("walk", _walk)
		sheet.set_shader_parameter("walker", cut["sheet"])
		sheet.set_shader_parameter("walker_cell", cut["cell"])
		sheet.set_shader_parameter("walker_box", cut["box"])


func _paint(shader: Shader, world: Dictionary, order: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = order
	mat.set_shader_parameter("hue", Color(str(world["color"])))
	mat.set_shader_parameter("pull", maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0))))
	return mat


func _hang(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	piece.extra_cull_margin = SIZE.y
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


## 바위는 구멍의 양옆과 뒤에, 작은 것은 앞에도: 문지기가 걸어 나오는 앞길은 비운다
func _stone_mesh(layout: MapLayout, at: Vector2, rng: RandomNumberGenerator, front: bool) -> ArrayMesh:
	var st := _begin()
	for i: int in STONES:
		if (i % 3 == 0) != front:
			continue
		var big := not front and i % 2 == 0
		var side := -1.0 if i % 4 < 2 else 1.0
		var spot := Vector2(side * rng.randf_range(2.0, 3.6), rng.randf_range(0.4, 1.4) if front else rng.randf_range(-1.8, 0.2))
		var cell := rng.randi_range(0, 3) if big else rng.randi_range(4, 7)
		var wide := rng.randf_range(0.85, 1.15) if big else rng.randf_range(0.36, 0.60)
		var root := Vector3(spot.x, layout.ground_height_at(at + spot) - position.y, spot.y)
		var tone := Color(rng.randf(), rng.randf(), rng.randf(), 0.0)
		for solid: float in [0.0, 1.0]:
			tone.a = solid
			st.set_color(tone)
			var half := wide * (0.5 if solid > 0.5 else 0.42)
			var page := Rect2(float(cell % 4) * 0.25, floorf(cell / 4.0) * 0.5, 0.25, 0.5) if solid > 0.5 else Rect2(0.0, 0.0, 1.0, 1.0)
			_quad(st, page, func(corner: Vector2) -> void:
				st.set_uv2(corner * half)
				st.add_vertex(root))
	return st.commit()


func _mote_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := _begin()
	for i: int in MOTES:
		st.set_color(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		_quad(st, Rect2(0.0, 0.0, 1.0, 1.0), func(corner: Vector2) -> void: st.add_vertex(Vector3(corner.x, corner.y, 0.0)))
	return st.commit()


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _quad(st: SurfaceTool, page: Rect2, put: Callable) -> void:
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		st.set_uv(page.position + page.size * Vector2(corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5))
		put.call(corner)
