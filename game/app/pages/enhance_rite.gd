## 강화 의식: 무기(또는 용사)가 어둠 속으로 떠올라 재료를 삼키고(먹기) → 달아오르고 → 내리치는 힘을 받고(beat) → 숨을 멈춘 뒤 → 새 단계로 터진다.
## 단계가 높을수록 길고 거세다 (PLAN). +11 부터는 용의 발톱이 할퀴며 용의 불로 달군다. 화면을 누르면 터지는 순간으로, 한 번 더 누르면 끝으로 건너뛴다.
## 재화와 단계는 이미 바뀌었고 여기서는 보여 주기만 한다. 끝나면 finished 를 부르고 스스로 사라진다
extends Control

signal finished

const STAGE := preload("res://game/app/pages/enhance_rite.gdshader")
const HALL := preload("res://game/app/pages/enhance_hall.gdshader")
const ROOM := preload("res://art/gacha/summon_bg.jpg")
const FORGE := preload("res://game/app/pages/enhance_item.gdshader")
const BEAST := preload("res://game/app/pages/enhance_beast.gdshader")
const Ascent := preload("res://game/app/pages/enhance_ascent.gd")
const BEAST_PIC := "res://art/raid/portrait.png"
const Sigil := preload("res://game/app/pages/enhance_sigil.gd")
const MIX := preload("res://game/ui/light_mix.gdshader")
const LIGHT := preload("res://game/ui/aura_light_2d.gdshader")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
const CLAW := preload("res://art/ui/icons/claw.png")
const COIN := preload("res://art/ui/icons/coin.png")
const FIRE := Color("ff9a45")
const MAX_PIECES := 11
const LIFT := 0.24
## 방 그림 (ROOM) 의 바닥 원: 가운데의 높이 · 반지름 (그림 높이 · 너비의 몫)
const ALTAR_AT := 0.722
const HALL_RING := 0.472
const BACK := 0.28
const FLY := 0.42
const HIT := 0.16
const GRAVITY := 1500.0
## 무기 둘레의 빛은 크게 그릴수록 덩어리져 보인다 → 전시대보다 낮춘다
const GAIN := 0.46
## 무대 빛의 세기 (+5 까지 · +10 까지 · 그 위): 낮은 단계는 담백하게
const FORCE: Array[float] = [0.58, 0.80, 1.0]
## [이 단계까지, 모으는 시간, 내리치는 번수, 그 사이, 숨 멈춤, 터진 뒤] — 뒤로 갈수록 길고 거세다
const PLAN: Array[Array] = [[5, 0.34, 1, 0.0, 0.07, 0.62], [10, 0.52, 2, 0.24, 0.10, 0.85], [99, 0.80, 3, 0.27, 0.42, 1.14]]
## 용사의 강화: 마법진을 긋는 동안 애태우느라 더 길다 (박동 = 한 획이 닫히는 때)
const CLIMB: Array[Array] = [[5, 0.62, 2, 0.56, 0.24, 1.15], [10, 0.70, 3, 0.62, 0.40, 2.10], [99, 0.80, 4, 0.62, 0.52, 1.90]]
## 발톱이 할퀴고 지나가는 방향
const RAKE: Array[float] = [0.72, 2.36, 1.42]

## 지금 화면을 쓰고 있는 의식의 수 (안내는 이것이 끝날 때까지 기다린다)
static var on_stage := 0
## 맨 앞의 의식 (뒤로 가기가 건너뛸 것). 화면을 떠나면 비운다
static var front: Control
var _tier := 0
var _age := 0.0
var _done := 0
var _burst_at := 1.0
var _end := 2.0
var _beats: Array[float] = []
var _heart := Vector2.ZERO
var _unit := 200.0
var _seat := Rect2()
var _tilt := 0.0
var _tone := Color.WHITE
var _level := 1
var _power := Vector2.ZERO
var _tex: Texture2D
var _whole := Vector2.ONE
var _pieces: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _roared := false
var _shock := 0.0
var _shake := Vector2.ZERO
var _t := 0.0
var _stage := ColorRect.new()
var _beast := ColorRect.new()
var _light := MeshInstance2D.new()
var _item := Control.new()
var _front := Control.new()
var _number := Sigil.new()
var _hero: HeroPreview
var _ascent: Ascent
## 지금 세운 자세 (공격 동작의 컷, 음수 = 대기)
var _pose := -1
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 90
	_stage.material = _shaded(STAGE)
	_beast.material = _shaded(BEAST)
	_item.material = _shaded(FORGE)
	_front.material = _shaded(MIX)
	_light.mesh = QuadMesh.new()
	_number.hide()
	for each: Control in [_stage, _beast, _item, _front, _number]:
		each.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item.draw.connect(_draw_item)
	_front.draw.connect(_draw_front)


static func _shaded(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


func _enter_tree() -> void:
	on_stage += 1
	front = self


func _exit_tree() -> void:
	on_stage -= 1
	if front == self:
		front = null


## 뒤로 가기: 의식이 있으면 화면을 누른 것처럼 건너뛴다. 없으면 false
static func pass_over() -> bool:
	if front == null:
		return false
	front.call("skip")
	return true


## host 의 화면 전체를 덮는다. seat = 무기가 지금 있는 자리(전역), purse = 재료가 나오는 자리(전역), power = 무기 빛의 세기 (전, 후)
static func forge(host: Control, tex: Texture2D, seat: Rect2, tilt: float, purse: Vector2, level: int, tone: Color, power: Vector2, price: Dictionary) -> Control:
	var rite := new()
	rite._tex = tex
	rite._whole = tex.get_size() * WeaponArtView.REACH / maxf(tex.get_width(), tex.get_height())
	rite._tilt = tilt
	rite._begin(host, seat, purse, level, tone, power, price)
	return rite


## 용사 화면이 그 용사를 보일 때: 의식의 그림을 뒤에서 읽어 둔다
static func prepare(level: int) -> void:
	Ascent.prefetch(level)


## 용사 화면이 사라질 때
static func let_go() -> void:
	Ascent.let_go()


## 용사의 강화: 마법진 위에서 솟았다가 내리꽂힌다 (enhance_ascent)
static func train(host: Control, hero: String, purse: Vector2, level: int, price: Dictionary) -> Control:
	var rite := new()
	rite._hero = HeroPreview.new()
	rite._hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rite._hero.show_hero(hero, Profile.worn_weapon(hero))
	rite._begin(host, Rect2(), purse, level, Color("ffd27a"), Vector2.ZERO, price)
	return rite


func _begin(host: Control, seat: Rect2, purse: Vector2, level: int, tone: Color, power: Vector2, price: Dictionary) -> void:
	_level = level
	_tone = tone
	_power = power
	_rng.seed = level * 97 + 5
	while level > int(PLAN[_tier][0]):
		_tier += 1
	var plan: Array = PLAN[_tier] if _hero == null else CLIMB[_tier]
	for i: int in int(plan[2]):
		_beats.append(LIFT + float(plan[1]) + i * float(plan[3]))
	_burst_at = _beats[-1] + HIT + float(plan[4])
	_end = _burst_at + float(plan[5]) + _back()
	top_level = true
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for each: CanvasItem in ([_stage, _beast, _light, _item] + ([_hero] if _hero != null else []) + [_front, _number]):
		add_child(each)
	if _hero != null:
		_stage.material = _shaded(HALL)
		_ascent = Ascent.new()
		add_child(_ascent.behind)
		move_child(_ascent.behind, _hero.get_index())
		add_child(_ascent.front)
		move_child(_ascent.front, _hero.get_index() + 1)
		for layer: Control in [_ascent.behind, _ascent.front]:
			layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for each: Control in [_stage, _beast, _item, _front]:
		each.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_unit = minf(size.x * 0.30, size.y * (0.20 if _hero == null else 0.185))
	_heart = Vector2(size.x * 0.5, size.y * (0.44 if _hero == null else 0.52))
	var home := get_global_transform().affine_inverse()
	_seat = Rect2(home * seat.position, seat.size) if seat.has_area() else Rect2(_heart - Vector2.ONE * _unit, Vector2.ONE * _unit * 2.0)
	_feed(home * purse, price)
	_ready_light()
	_ready_beast()
	_place_number()
	Sfx.play("raid_roar" if _tier == 2 else "gacha_rise" if _hero == null else "gacha_charge")
	_process(0.0)


func _ready_light() -> void:
	_light.visible = _tex != null and _power.y > 0.0
	if _light.visible:
		_light.material = AuraLook.blade(LIGHT, _tex, _whole, _tone, _power.y, GAIN)
	if _hero != null:
		_hero.size = Vector2.ONE * _unit * 2.3
		_hero.pivot_offset = _hero.size * Vector2(0.5, 0.975)
		_hero.travel(Vector2.DOWN)
		_hero.travel(Vector2.ZERO)
		for layer: Control in [_front, _number, _ascent.front]:
			layer.z_index = 40
		_ascent.begin(_tier, _heart + Vector2(0.0, _unit * 1.05), maxf(_hero.stature(), _unit * 1.7), size.x, LIFT * 0.6, _beats, _burst_at, _end)
		_ready_hall()
		return
	var mat := _item.material as ShaderMaterial
	mat.set_shader_parameter("forge_tone", Vector3(_hue().r, _hue().g, _hue().b))
	mat = _stage.material as ShaderMaterial
	mat.set_shader_parameter("grade", 3.0)
	mat.set_shader_parameter("rite_tone", Vector3(pow(_tone.r, 1.7), pow(_tone.g, 1.7), pow(_tone.b, 1.7)))
	mat.set_shader_parameter("rite_force", FORCE[_tier])
	mat.set_shader_parameter("rite_fire", 1.0 if _tier == 2 else 0.0)
	mat.set_shader_parameter("rite_unit", _unit)
	mat.set_shader_parameter("rite_ratio", size)
	mat.set_shader_parameter("rite_glare", Calm.light())


## 신의 축복과 같은 성소를 깐다: 바닥에 새겨진 원과 마법진의 테가 겹치고, 화면의 위아래를 다 덮는다
func _ready_hall() -> void:
	var foot := _ascent.sole()
	var shape := float(ROOM.get_height()) / ROOM.get_width()
	var tall := maxf(_ascent.rim() / HALL_RING * shape, maxf(foot.y / ALTAR_AT, (size.y - foot.y) / (1.0 - ALTAR_AT)))
	var mat := _stage.material as ShaderMaterial
	for pair: Array in [["hall", ROOM], ["grade", 3.0], ["hall_area", size], ["hall_foot", foot], ["hall_unit", _ascent.stature()], ["hall_tone", Ascent.TONE[_tier]], ["hall_glare", Calm.light()],
			["hall_box", Vector4(foot.x - tall / shape * 0.5, foot.y - tall * ALTAR_AT, tall / shape, tall)]]:
		mat.set_shader_parameter(pair[0], pair[1])


## 어둠이 뒤 화면을 다 가린 뒤에 방이 드러난다: 두 화면이 비쳐 겹치지 않는다
func _paint_hall(beat: float) -> void:
	var mat := _stage.material as ShaderMaterial
	for pair: Array in [["clock", _t], ["hall_dark", smoothstep(0.0, LIFT * 0.7, _age)], ["hall_show", smoothstep(LIFT * 0.7, LIFT * 0.7 + 0.45, _age)], ["hall_light", _ascent.radiance()], ["hall_beat", beat * Calm.light()],
			["hall_since", _age - _burst_at], ["hall_lift", _ascent.height() / _ascent.stature()], ["hall_door", _ascent.door()]]:
		mat.set_shader_parameter(pair[0], pair[1])


## 첫 획이 닫히면 기를 모으는 자세로 떠오르고, 착지하면 잠깐 웅크렸다 일어선다
func _strike_pose() -> void:
	var poses: Dictionary = GameDB.bal("rite_pose", {})
	var name_of := ""
	if _age >= _beats[0] and _age < _burst_at:
		name_of = "rise"
	elif _age >= _burst_at and _age < _burst_at + float(poses.get("stay", 0.4)):
		name_of = "land"
	var frame := -1
	if name_of != "":
		var frames: Dictionary = poses.get(name_of, {})
		frame = int(frames.get(_hero.class_id, frames.get("default", 0)))
	if frame != _pose:
		_pose = frame
		_hero.hold(frame)


func _ready_beast() -> void:
	_beast.visible = _tier == 2 and _hero == null
	if not _beast.visible:
		return
	var mat := _beast.material as ShaderMaterial
	mat.set_shader_parameter("grade", 3.0)
	mat.set_shader_parameter("beast_pic", load(BEAST_PIC))
	mat.set_shader_parameter("beast_ratio", size)
	mat.set_shader_parameter("beast_heart", _heart)
	mat.set_shader_parameter("beast_unit", _unit)
	mat.set_shader_parameter("beast_glare", Calm.light())


## 용: 눈이 먼저 뜨고 → 몸이 드러나고 → 할퀼 때마다 덮쳐 오고 → 마지막에 불을 뿜은 뒤 재로 흩어진다
func _paint_beast(beat: float, leave: float) -> void:
	if not _beast.visible:
		return
	var since := _age - _burst_at
	var from: float = _beats[-1] + HIT * 0.7
	var breath := smoothstep(from, from + 0.16, _age) if since < 0.0 else exp(-since * 7.0)
	if breath > 0.05 and not _roared and since < 0.0:
		_roared = true
		Sfx.play("raid_breath")
	var mat := _beast.material as ShaderMaterial
	mat.set_shader_parameter("clock", _t)
	mat.set_shader_parameter("beast_eyes", smoothstep(0.10, 0.30, _age) * leave)
	mat.set_shader_parameter("beast_show", smoothstep(0.30, _beats[0] - 0.10, _age) * leave)
	mat.set_shader_parameter("beast_lunge", beat)
	mat.set_shader_parameter("beast_breath", breath)
	mat.set_shader_parameter("beast_melt", clampf((since - 0.06) / 0.62, 0.0, 1.0))


func _hue() -> Color:
	return FIRE if _tier == 2 else _tone


## 쓴 재료: 발톱은 쓴 수만큼, 같은 물건(중복)은 그 그림으로, 코인은 몇 닢만
func _feed(from: Vector2, price: Dictionary) -> void:
	var list: Array[Texture2D] = []
	for i: int in int(price.get("claws", 0)):
		list.append(CLAW)
	for i: int in (int(price.get("dupes", 0)) if _tex != null else 0):
		list.append(_tex)
	for i: int in 4 + _tier:
		list.append(COIN)
	list.resize(mini(list.size(), MAX_PIECES))
	var span: float = _beats[0] - FLY - LIFT * 0.3
	for i: int in list.size():
		var fan := (i - (list.size() - 1) * 0.5) / maxf(1.0, list.size() * 0.5)
		_pieces.append({ "tex": list[i], "at": LIFT * 0.3 + maxf(0.0, span) * i / maxf(1.0, list.size() - 1.0), "from": from, "fan": fan, "landed": false })


func _place_number() -> void:
	var cap := _unit * (0.80 if _tier == 2 else 0.70)
	if _hero != null:
		cap = minf(_unit * (0.86 + 0.08 * _tier), size.x * 0.21)
	var middle := _heart + Vector2(0.0, minf(_unit * (1.34 if _hero == null else 1.24) + cap * 0.5, size.y - _heart.y - cap * 0.74))
	if _hero == null:
		_number.engrave(T.t("enhance.level", [_level]), middle, cap, _hue(), 0.22, 0.07)
	else:
		_number.engrave(T.t("enhance.level", [_level]), middle, cap, Ascent.NUMBER[_tier], 0.34, 0.13)


## 물러나는 초: 용사의 강화는 마법진이 문처럼 열리며 끝난다
func _back() -> float:
	return BACK if _hero == null else Ascent.CLOSE


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed and _age > 0.12:
		skip()
		accept_event()


## 터지기 전이면 터지는 순간으로, 터진 뒤면 물러나는 때로
func skip() -> void:
	if _age < _burst_at:
		for piece: Dictionary in _pieces:
			piece["landed"] = true
		_done = _beats.size()
		_age = _burst_at
	else:
		_age = maxf(_age, _end - _back())


func burst_time() -> float:
	return _burst_at


func length() -> float:
	return _end


## 첫 장면이 늦게 떠도 연출을 건너뛰지 않게 한 번에 나아가는 때를 막는다
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if _ascent != null:
		delta *= _ascent.pace()
	_t += delta
	_age += delta
	while _done < _beats.size() and _age >= _beats[_done]:
		_strike(_done)
		_done += 1
	if _age >= _burst_at and not _number.visible:
		_open()
	for piece: Dictionary in _pieces:
		if not bool(piece["landed"]) and _age >= float(piece["at"]) + FLY:
			piece["landed"] = true
			_shock = maxf(_shock, 0.35)
			_scatter(3, 210.0, 0.35)
	_shock = maxf(0.0, _shock - delta * 5.2)
	var force := _shock * _shock * _unit * 0.13 * Calm.shake()
	_shake = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * force
	_fly_sparks(delta)
	_paint()
	if _ascent != null:
		pivot_offset = _heart
		scale = Vector2.ONE * maxf(1.0, _ascent.zoom())
	if _age >= _end:
		set_process(false)
		finished.emit()
		queue_free()


func _strike(index: int) -> void:
	if _hero != null:
		_shock = 0.42
		Sfx.play("gacha_beat")
		Sfx.play("gacha_tense" if index == _beats.size() - 2 else "land_holy_light")
		return
	_shock = 1.0 if _tier == 2 else 0.75
	_scatter(16 + 9 * _tier, 620.0 + 130.0 * _tier, 0.62)
	var last := index == _beats.size() - 1
	Sfx.play("raid_shell" if _tier == 2 and last else "atk_hammer")
	Sfx.play("gacha_crack" if last else "gacha_beat")


func _open() -> void:
	_shock = 1.35 if _tier == 2 else 1.0
	_number.show()
	if _hero != null:
		_shock = 1.15 + 0.25 * _tier
		Sfx.play("gacha_legend" if _tier == 2 else "gacha_rare" if _tier == 1 else "gacha_burst")
		Sfx.play("land_earth_slam")
		if _tier > 0:
			Sfx.play("raid_roar")
		if _hero.aura != null:
			_hero.aura.burst()
		return
	_scatter(46 + 34 * _tier, 900.0 + 190.0 * _tier, 1.05)
	Sfx.play("gacha_legend" if _tier == 2 else "gacha_burst")


## 모인 힘 0 ~ 1 (터지면 식는다)
func _heat() -> float:
	if _age < _burst_at:
		var share := clampf((_age - LIFT * 0.6) / maxf(0.01, _burst_at - LIFT * 0.6), 0.0, 1.0)
		return 0.10 + 0.90 * share * share
	return exp(-(_age - _burst_at) * 2.4)


func _hush() -> float:
	if _tier == 2:
		return 0.0
	var start := _beats[-1] + HIT
	return smoothstep(start, _burst_at, _age) if _age < _burst_at and _age > start else 0.0


func _paint() -> void:
	var enter := smoothstep(0.0, LIFT, _age)
	var leave := 1.0 - smoothstep(_end - BACK, _end, _age) if _hero == null else 1.0
	var heat := _heat()
	var since := _age - _burst_at
	var beat := 0.0
	for at: float in _beats:
		if _age >= at:
			beat = maxf(beat, exp(-(_age - at) * 11.0))
	if _hero == null:
		var mat := _stage.material as ShaderMaterial
		for pair: Array in [["clock", _t], ["rite_heart", _heart + _shake], ["rite_dim", enter * leave], ["rite_heat", heat * (1.0 - 0.85 * _hush())], ["rite_beat", beat * Calm.light()], ["rite_since", since if since >= 0.0 else 9.0]]:
			mat.set_shader_parameter(pair[0], pair[1])
	_paint_beast(beat, leave)
	_paint_item(enter, leave, heat, beat)
	if _hero != null:
		_paint_hall(beat)
	var closing := _end - _back()
	_number.paint(since - 0.06, 1.0 - smoothstep(closing - (0.12 if _hero == null else 0.0), closing + (0.05 if _hero == null else 0.18), _age))
	_front.modulate.a = leave
	_front.queue_redraw()


## 무기의 자리: 전시대 → 가운데 → (터진 뒤) 전시대로
func _paint_item(enter: float, leave: float, heat: float, beat: float) -> void:
	var away := minf(1.0 - pow(1.0 - enter, 3.0), leave)
	var since := _age - _burst_at
	var swell := 1.0 - 0.10 * _hush() - 0.07 * beat
	if since >= 0.0:
		swell = 1.0 + 0.24 * exp(-since * 6.0) * cos(since * 17.0)
	var tremble := Vector2(sin(_t * 91.0), cos(_t * 77.0)) * _unit * 0.016 * heat * Calm.shake() * (1.0 if since < 0.0 else 0.0)
	var at := _seat.get_center().lerp(_heart, away) + tremble + _shake * 0.6 + Vector2(0.0, sin(_t * 2.6) * _unit * 0.025 * away)
	if _hero != null:
		_ascent.paint(_age)
		_strike_pose()
		_hero.position = _heart + Vector2(0.0, _unit * 1.05 - _ascent.height()) + _shake * 0.6 + tremble * 0.7 - _hero.pivot_offset
		_hero.scale = _ascent.squash()
		_hero.gust(_ascent.gust(), _ascent.tone(), _t)
		var melt := _ascent.melt()
		var bright := maxf(0.75 * exp(-since * 7.0) if since >= 0.0 else 0.30 * heat, minf(1.0, melt * 2.2))
		_hero.modulate = Color(1, 1, 1).lerp(Color(1.9, 1.6, 1.25), bright)
		_hero.modulate.a = smoothstep(LIFT * 0.85, LIFT * 1.7, _age) * (1.0 - melt)
		return
	var full := Vector2(_tex.get_size()) * _unit * 2.0 / maxf(_tex.get_width(), _tex.get_height())
	var pic := _seat.size.lerp(full * 1.22, away) * swell
	var turn := lerpf(_tilt, WeaponArtView.UPRIGHT, away)
	var mat := _item.material as ShaderMaterial
	mat.set_shader_parameter("forge_heat", clampf(maxf(pow(heat, 0.62) if since < 0.0 else heat, beat * 0.9), 0.0, 1.0))
	mat.set_shader_parameter("forge_line", clampf((_age - LIFT * 0.5) / maxf(0.01, _beats[0] - LIFT * 0.5), 0.0, 1.0) * 1.2)
	_item.set_meta("pose", [at, turn, pic])
	_item.queue_redraw()
	if _light.visible:
		(_light.mesh as QuadMesh).size = (_whole + Vector2.ONE * AuraLook.MARGIN * 2.0) * pic.x / _whole.x
		_light.transform = Transform2D(turn, Vector2(1, -1), 0.0, at)
		var glow := _light.material as ShaderMaterial
		glow.set_shader_parameter("blade_power", _power.x * (0.35 + 0.65 * heat) if since < 0.0 else maxf(_power.y, 1.1 * heat))
		AuraLook.tune(glow, _t, heat * 0.8 if since < 0.0 else 1.5 * heat, 0.0, lerpf(1.0, 0.45 + 0.55 * heat, away) if since < 0.0 else 1.0)
		AuraLook.rise(glow, _light.transform.affine_inverse().basis_xform(Vector2.UP))


func _draw_item() -> void:
	if _tex == null or not _item.has_meta("pose"):
		return
	var pose: Array = _item.get_meta("pose")
	_item.draw_set_transform(pose[0], pose[1])
	_item.draw_texture_rect(_tex, Rect2(-(pose[2] as Vector2) * 0.5, pose[2]), false)


## 쇠를 때린 듯 튀는 불똥: 위로 부채꼴, 무게가 있어 떨어지고 바닥에서 한 번 튄다
func _scatter(count: int, speed: float, life: float) -> void:
	var scale_px := _unit / 200.0
	for i: int in count:
		var way := Vector2.from_angle(_rng.randf_range(-PI, PI))
		way.y = way.y * 0.75 - 0.42
		var hot := _rng.randf()
		_sparks.append({ "at": _heart + way * _unit * _rng.randf_range(0.10, 0.42), "go": way * speed * scale_px * _rng.randf_range(0.35, 1.15),
				"life": life * _rng.randf_range(0.55, 1.25), "age": 0.0, "wide": _rng.randf_range(3.0, 7.5) * scale_px, "tone": _hue().lerp(Color.WHITE, hot * 0.7) })


func _fly_sparks(delta: float) -> void:
	var floor_y := _heart.y + _unit * 1.16
	for spark: Dictionary in _sparks:
		spark["age"] = float(spark["age"]) + delta
		var go: Vector2 = spark["go"]
		go.y += GRAVITY * _unit / 200.0 * delta
		go *= exp(-1.5 * delta)
		var at: Vector2 = spark["at"] + go * delta
		if at.y > floor_y and go.y > 0.0:
			at.y = floor_y
			go = Vector2(go.x * 0.55, -go.y * 0.38)
		spark["at"] = at
		spark["go"] = go
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["age"]) < float(s["life"]))


func _add(tex: Texture2D, at: Vector2, extent: Vector2, tone: Color, power: float) -> void:
	_front.draw_texture_rect(tex, Rect2(at - extent * 0.5, extent), false, Color(tone.r * power, tone.g * power, tone.b * power, 0.0))


func _draw_front() -> void:
	for piece: Dictionary in _pieces:
		_draw_piece(piece)
	for i: int in (_beats.size() if _hero == null else 0):
		var since := _age - _beats[i]
		if since >= 0.0 and since < 0.46 and _age < _burst_at + 0.1:
			if _tier == 2:
				_draw_rake(RAKE[i % RAKE.size()], since)
			_draw_impact(since)
	for spark: Dictionary in _sparks:
		var go: Vector2 = spark["go"]
		var left := 1.0 - float(spark["age"]) / float(spark["life"])
		var wide: float = spark["wide"]
		_front.draw_set_transform(spark["at"], go.angle())
		_add(GLOW, Vector2.ZERO, Vector2(wide * 2.0 + go.length() * 0.034, wide) * (0.5 + 0.5 * left), spark["tone"], minf(1.0, left * 1.8) * 1.25)
		_front.draw_set_transform(Vector2.ZERO)
		_add(GLOW, spark["at"], Vector2.ONE * wide * 5.0, _hue(), 0.20 * left)


func _path(piece: Dictionary, t: float) -> Vector2:
	var from: Vector2 = piece["from"]
	var fan: float = piece["fan"]
	var out := from + Vector2(_unit * 1.5 * fan, -_unit * (0.7 + 0.35 * absf(fan)))
	var near := _heart + Vector2(_unit * 2.1 * fan, _unit * 0.5 * (1.0 - absf(fan)) - _unit * 0.8)
	return from.bezier_interpolate(out, near, _heart, t * t * (1.6 - 0.6 * t))


func _draw_piece(piece: Dictionary) -> void:
	var t := (_age - float(piece["at"])) / FLY
	if t <= 0.0 or t >= 1.0 or bool(piece["landed"]):
		return
	for j: int in range(1, 9):
		_add(GLOW, _path(piece, maxf(0.0, t - j * 0.026)), Vector2.ONE * _unit * (0.26 - j * 0.022), _hue(), 0.34 * (1.0 - j / 9.0))
	var at := _path(piece, t)
	_add(GLOW, at, Vector2.ONE * _unit * 0.46, _hue(), 0.55)
	var tex: Texture2D = piece["tex"]
	var side := Vector2(tex.get_size()) * _unit * lerpf(0.34, 0.15, t) / maxf(tex.get_width(), tex.get_height())
	_front.draw_set_transform(at, t * 5.0 + float(piece["fan"]) * 2.0)
	_front.draw_texture_rect(tex, Rect2(-side * 0.5, side), false)
	_front.draw_set_transform(Vector2.ZERO)


## 내리친 자리: 세로로 꽂히는 빛 + 번쩍이는 별
func _draw_impact(since: float) -> void:
	var fade := exp(-since * 13.0) * Calm.light()
	if _tier < 2:
		_add(GLOW, _heart + Vector2(0.0, -_unit * 1.5), Vector2(_unit * (0.62 - 0.9 * since), _unit * 5.0), _hue().lerp(Color.WHITE, 0.45), fade * 1.15)
	_add(SPARK, _heart, Vector2.ONE * _unit * (1.5 + 5.0 * since), Color("fff0cf"), fade)
	_add(GLOW, _heart, Vector2(_unit * (2.6 + 9.0 * since), _unit * 0.24), _hue().lerp(Color.WHITE, 0.4), fade * 0.9)


## 용의 발톱 세 가닥이 할퀴고 지나간 자리: 앞이 빠르게 달리고 뒤부터 식는다. 가운데가 희고 가장자리로 갈수록 스러진다
func _draw_rake(angle: float, since: float) -> void:
	var head := 1.0 - pow(1.0 - clampf(since / 0.11, 0.0, 1.0), 2.0)
	var tail := clampf((since - 0.05) / 0.38, 0.0, 1.0)
	var along := Vector2.from_angle(angle)
	var across := along.orthogonal()
	for k: int in 3:
		var reach := _unit * (2.05 if k == 1 else 1.62)
		var mid := _heart + across * (k - 1) * _unit * 0.46 + along * _unit * 0.10 * (k - 1)
		var spine := PackedVector2Array()
		var wide := PackedFloat32Array()
		for s: int in 25:
			var u := s / 24.0
			var span := maxf(0.02, head - tail * 0.55)
			wide.append(pow(sin(PI * clampf((u - tail * 0.55) / span, 0.0, 1.0)), 0.8) * _unit * (0.92 + 0.16 * sin(u * 31.0 + k * 2.0 + since * 40.0)) if u <= head else 0.0)
			spine.append(mid + along * (u - 0.5) * 2.0 * reach + across * sin(PI * u) * _unit * 0.34)
		for layer: Array in [[0.34, FIRE.darkened(0.25), 0.42], [0.17, FIRE, 0.80], [0.060, Color("fff6dc"), 1.0]]:
			_blade_light(spine, wide, across, float(layer[0]), layer[1], float(layer[2]) * (1.0 - tail))


func _blade_light(spine: PackedVector2Array, wide: PackedFloat32Array, across: Vector2, share: float, tone: Color, power: float) -> void:
	var core := Color(tone.r * power, tone.g * power, tone.b * power, 0.0)
	var zero := Color(0, 0, 0, 0)
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	for i: int in spine.size() - 1:
		if wide[i] + wide[i + 1] < 1.0:
			continue
		for side: float in [-0.55, 1.0]:
			var a := spine[i] + across * wide[i] * share * side
			var b := spine[i + 1] + across * wide[i + 1] * share * side
			_front.draw_primitive(PackedVector2Array([spine[i], spine[i + 1], b, a]), PackedColorArray([core, core, zero, zero]), uv)
