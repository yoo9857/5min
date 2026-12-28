## 전투 연출 층. 피해 숫자와 체력은 전장의 좌표를 화면에 투영해 HUD 밑 한 층에서 그린다.
## 글자 · 파편은 미리 만들어 둔 것을 돌려 쓴다 (모자라면 가장 오래된 것부터). 수치는 balance.json 의 fx.
class_name BattleFx
extends Node3D

const GOLD_TEXT_COLOR := Color("ffdc55")
## 공명 필살기 (용사와 무기가 같은 스킬): 머리 위 이름이 「공명 · 스킬」로 크게, 그 자리에 금빛 섬광과 마법진 빛이 한 번 더
const RESONANCE_COLOR := Color("ffd75a")
const RESONANCE_FONT := 1.2
const HIT_TEXT_COLOR := Color("fff7df")
const CRIT_TEXT_COLOR := Color("ff983c")
## 상성: 약점을 찌른 숫자는 금빛으로 크게, 안 통한 숫자는 잿빛으로 작게
const STRONG_TEXT_COLOR := Color("ffe45c")
const DULL_TEXT_COLOR := Color("aab2c4")
const HURT_COLOR := Color("ff6057")
const OUTLINE_COLOR := Color("291722")
const BURST_FALLBACK_COLOR := Color(0.9, 0.9, 0.85)
const MAX_BARS := 14
## 피해 숫자의 글자 크기는 이 간격으로만: 크기마다 글자판(그래픽 메모리)이 따로 생겨 판이 길수록 쌓인다
const TEXT_STEP := 4
const TEXT_ROWS := [0, -1, 1, -2, 2, -3, 3]

const STONE_LIGHT := "holy_light"
const STONE_REACH := 7.5
const SKILL_FX := preload("res://game/battle/skill_fx.gd")
const CAMERA_KICK := preload("res://game/battle/camera_kick.gd")
const HERO_FX := preload("res://game/battle/hero_fx.gd")
const FOE_FX := preload("res://game/battle/foe_fx.gd")
const TOWER_FX := preload("res://game/battle/tower_fx.gd")
var skill_fx := SKILL_FX.new()
## 기술의 장면 (data/config/skill_fx.json) · 기본 공격의 불길 · 불티 (잿불룡의 불과 같은 방식)
var plasma := HERO_FX.new()
## 마물의 타격 효과 (data/config/foe_fx.json). 겨울 고개는 같은 역할도 종마다 모습이 달라 stage_id 로 가린다
var foes := FOE_FX.new()
## 타워 공격의 장면 (data/config/tower_fx.json)
var towers := TOWER_FX.new()
var stage_id := ""
## 타격 순간의 화면 흔들림 (balance fx.shake)
var kick := CAMERA_KICK.new()
var raid_dragon: RaidDragon:
	set(value):
		raid_dragon = value
		plasma.duel = value != null
		towers.beds.veil = plasma.beds.veil
var _overlay := Node2D.new()
var _texts: Array[Label] = []
var _text_runs: Array[Dictionary] = []
var _next_text := 0
var _bursts: Array[CPUParticles3D] = []
var _next_burst := 0
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _hero_gap := 0.3
var _showing_marks := false
var _punch_cooldown := 0.0
var _heavy_this_frame := false
var _impacts_this_frame := 0
## 이번 프레임에 띄운 피해 숫자 수 (한 프레임에 너무 많이 뜨지 않게)
var _shown_this_frame := 0
var _edge_wait := 0.0
## 이번 프레임에 띄운 치명타 숫자 수. 치명타는 보통 숫자 한도와 따로 세어 밀리지 않지만, 범위 스킬이 수십 마리에 치명타를 내면
## 글자 배치가 프레임을 멈추므로 (치명타 30개 = 이 PC 에서 8ms) 따로 한도를 둔다
var _crits_this_frame := 0
## 이번 프레임에 파편 · 골드 글자를 띄운 쓰러짐 수. 넘친 쓰러짐의 골드는 _spill_gold 에 모아 다음 프레임에 한 줄로
var _kills_this_frame := 0
## 방금 속성으로 흩어진 자리: 거기서는 마물 색 연기와 파편을 겹치지 않는다
var _fell_at := Vector3.INF
var _spill_gold := 0
var _spill_at := Vector3.ZERO
var staged := false


func _ready() -> void:
	_cfg = GameDB.bal("fx", {})
	_hero_gap = float(GameDB.bal("ui.head_bar_gap", _hero_gap))
	if not staged:
		skill_fx.setup(self)
		prepare_scenes()
	kick.setup(_cfg.get("shake", {}))
	add_child(_overlay)
	_overlay.draw.connect(_draw_marks)
	var font := UiTheme.font_for(TranslationServer.get_locale())
	for i: int in int(_cfg.get("text_pool", 48)):
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if font != null:
			label.add_theme_font_override("font", font)
		label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
		label.visible = false
		_overlay.add_child(label)
		_texts.append(label)
		_text_runs.append({})
	for i: int in int(_cfg.get("burst_pool", 10)):
		var burst := _make_burst()
		add_child(burst)
		_bursts.append(burst)
	Events.monster_hit.connect(_on_monster_hit)
	Events.monster_impact.connect(_on_monster_impact)
	Events.monster_killed.connect(_on_monster_killed)
	Events.monster_fell.connect(_on_monster_fell)
	Events.ground_shook.connect(_on_ground_shook)
	Events.hero_skill_charging.connect(_on_skill_charging)
	Events.hero_skill_fired.connect(_on_skill_fired)
	Events.showdown_started.connect(func(_id: String) -> void: _on_stone_light())
	Events.showdown_won.connect(_on_stone_light)
	Events.hero_skill_pulsed.connect(_on_skill_pulsed)
	Events.hero_blow_landed.connect(_on_blow)
	Events.hero_finisher_fired.connect(_on_finisher_fired)
	Events.hero_stomped.connect(_on_stomp)
	Events.hero_volley_fired.connect(_on_volley)
	Events.monster_attacked.connect(_on_foe_swing)
	Events.monster_winding.connect(_on_foe_winding)
	Events.player_hurt.connect(_on_player_hurt)


## 기술 · 마물 · 타워의 장면을 그릴 준비. 전투를 바로 열면 _ready 가, 로비에서 출전하면 FieldEntry 가 부른다: 새 묶음은 여기에만 더한다
func prepare_scenes() -> void:
	plasma.setup(self)
	foes.setup(self)
	towers.setup(self)
	Events.tower_fired.connect(towers.fired)
	Events.tower_struck.connect(towers.struck)
	Events.tower_shone.connect(towers.shine)
	Events.tower_breathed.connect(towers.breathe)
	Events.tower_touched.connect(towers.touch)


func _make_burst() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(_cfg.get("burst_count", 12))
	p.lifetime = float(_cfg.get("burst_sec", 0.45))
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = float(_cfg.get("burst_speed", 3.2)) * 0.5
	p.initial_velocity_max = float(_cfg.get("burst_speed", 3.2))
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.85, 1.4, 0.66) * float(_cfg.get("burst_size", 0.16))
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	return p


func _process(delta: float) -> void:
	skill_fx.tick(delta)
	_shown_this_frame = 0
	_crits_this_frame = 0
	_kills_this_frame = 0
	if _spill_gold > 0:
		_show_gold(_spill_gold, _spill_at)
		_spill_gold = 0
	_punch_cooldown = maxf(0.0, _punch_cooldown - delta)
	_edge_wait = maxf(0.0, _edge_wait - delta)
	_heavy_this_frame = false
	_impacts_this_frame = 0
	var marks := get_tree().has_group(Monster.WOUNDED_GROUP)
	if marks or _showing_marks:
		_overlay.queue_redraw()
	_showing_marks = marks
	var cam := get_viewport().get_camera_3d()
	kick.tick(delta, cam)
	var hero := get_tree().get_first_node_in_group("players") as Player
	plasma.tick(delta, cam, hero)
	foes.tick(delta, cam, hero)
	towers.tick(delta, cam, hero)
	var protected := _protected_bounds(cam)
	for i: int in _texts.size():
		var run: Dictionary = _text_runs[i]
		if run.is_empty():
			continue
		run["t"] = float(run["t"]) + delta
		var k := float(run["t"]) / float(run["life"])
		if k >= 1.0:
			_texts[i].visible = false
			_text_runs[i] = {}
			continue
		_place_text(i, cam, k, protected)


func _place_text(i: int, cam: Camera3D, k: float, protected: Array[Rect2]) -> void:
	var run := _text_runs[i]
	var origin: Vector3 = run["from"]
	var label := _texts[i]
	label.visible = cam != null and not cam.is_position_behind(origin)
	if not label.visible:
		return
	var center := cam.unproject_position(origin) + (run["offset"] as Vector2)
	center.y -= float(run["rise"]) * k * (2.0 - k)
	label.position = (center - label.pivot_offset).round()
	label.modulate.a = 1.0 - smoothstep(0.6, 1.0, k)
	label.scale = Vector2.ONE * lerpf(float(run["pop"]), 1.0, smoothstep(0.0, 0.25, k))
	var bounds := Rect2(center - label.pivot_offset * label.scale, label.size * label.scale).grow(3.0)
	run["bounds"] = bounds
	var remaining := float(run["rise"]) * (1.0 - k) * (1.0 - k)
	run["track"] = bounds.grow(4.0).grow_side(SIDE_TOP, remaining)
	var overlap := 0.0
	for zone: Rect2 in protected:
		overlap = maxf(overlap, zone.intersection(bounds).get_area())
	if overlap > 0.0:
		label.modulate.a *= 1.0 - smoothstep(0.0, 0.55, overlap / bounds.get_area())


## 땅의 높이를 넘긴다: 기술과 타워가 바꾼 땅이 비탈을 따라 눕는다
func use_ground(layout: MapLayout) -> void:
	plasma.beds.layout = layout
	towers.beds.layout = layout


func finish() -> void:
	skill_fx.clear()
	plasma.clear()
	foes.clear()
	towers.clear()
	kick.release(get_viewport().get_camera_3d())
	_overlay.hide()


## 지금 떠 있는 글자 수 (테스트 · 검증용)
func shown_texts() -> int:
	var n := 0
	for run: Dictionary in _text_runs:
		if not run.is_empty():
			n += 1
	return n


## 마물마다 제 타격 효과. 무리가 한꺼번에 때려 다 그릴 수 없을 때는 작은 자국만 남긴다. 화면 밖의 정예 · 보스는 화면을 흔들지 않는다
func _on_foe_swing(id: String, from: Vector3, target: Vector3) -> void:
	var key := GameDB.FROST.look(stage_id, id)
	var at := foes.strike(key, from, target)
	if not at.is_finite():
		skill_fx.contact(id, from, target, foes.spec_of(key).get("hue", HIT_TEXT_COLOR))
		return
	var spec := foes.spec_of(key)
	if spec.has("flash"):
		skill_fx.flash(at, spec["hue"], float(spec["flash"]))
	if spec.has("kick") and _on_screen(at):
		kick.add(float(spec["kick"]), _axis(target - from))


func _on_foe_winding(id: String, unit: Node3D, way: Vector3, sec: float) -> void:
	foes.gather(GameDB.FROST.look(stage_id, id), unit, way, sec)


func _on_screen(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and not cam.is_position_behind(at) and get_viewport().get_visible_rect().has_point(cam.unproject_position(at))


func _on_monster_impact(at: Vector3, push: Vector3, hue: Color, crit: bool, force: float) -> void:
	if hue.a <= 0.0:
		hue = CRIT_TEXT_COLOR if crit else Color("ffce74")
	var inked := hue.is_equal_approx(SKILL_FX.STYLE.INK_LIGHT)
	if crit and not inked:
		skill_fx.critical(at, hue)
	if _impacts_this_frame >= 4:
		return
	_impacts_this_frame += 1
	if inked:
		plasma.ink_hit(at, push)
		return
	var weight := clampf(force, 0.3, 1.6)
	skill_fx.shock(at, hue, _axis(push), 0.44 + 0.5 * weight, 0.15 + 0.07 * weight, true)


func _on_monster_hit(at: Vector3, amount: float, crit: bool, edge := 1.0) -> void:
	if not bool(Profile.setting("damage_numbers")):
		return
	if crit:
		if _crits_this_frame >= int(_cfg.get("crit_per_frame", 8)):
			return
		_crits_this_frame += 1
	elif _shown_this_frame >= int(_cfg.get("text_per_frame", 6)):
		return
	_shown_this_frame += 1
	var spread := float(_cfg.get("text_spread", 0.35))
	var from := at + Vector3(_rng.randf_range(-spread, spread), float(_cfg.get("text_height", 1.4)) * 1.42, 0.0)
	var boss := is_instance_valid(raid_dragon) and at.is_equal_approx(raid_dragon.global_position)
	var strong := edge >= float(_cfg.get("edge_strong", 1.3))
	var dull := edge <= float(_cfg.get("edge_dull", 0.65))
	var color := CRIT_TEXT_COLOR if crit else (STRONG_TEXT_COLOR if strong else (DULL_TEXT_COLOR if dull else HIT_TEXT_COLOR))
	var font := float(_cfg.get("crit_font", 64)) if crit else float(_cfg.get("hit_font", 40)) * (float(_cfg.get("strong_size", 1.0)) if strong else (float(_cfg.get("dull_size", 1.0)) if dull else 1.0))
	_show_text(str(maxi(1, roundi(amount))) + ("!" if crit else ""), from, color, int(font), float(_cfg.get("crit_pop", 1.8)) if crit else float(_cfg.get("hit_pop", 1.3)), boss)
	if (strong or dull) and _edge_wait <= 0.0:
		_edge_wait = float(_cfg.get("edge_word_sec", 1.0))
		_show_text(T.t("element.hit_strong" if strong else "element.hit_clang"), from + Vector3.UP * 0.5, color, int(font), float(_cfg.get("hit_pop", 1.3)))


## 한 프레임에 kill_per_frame 마리까지만 파편 · 골드 글자. 필살기로 수십 마리가 한꺼번에 쓰러지면 글자 배치가 프레임을 멈춘다
## (72마리 = 이 PC 에서 16ms). 넘친 골드는 버리지 않고 다음 프레임에 "+합계" 한 줄로.
func _on_monster_killed(monster_id: String, at: Vector3, gold: int) -> void:
	_kills_this_frame += 1
	if _kills_this_frame > int(_cfg.get("kill_per_frame", 6)):
		_spill_gold += maxi(0, gold)
		_spill_at = at
		return
	var burst := _bursts[_next_burst % _bursts.size()] if not _bursts.is_empty() else null
	_next_burst += 1
	var def: Dictionary = GameDB.monsters.get(GameDB.FROST.role_id(monster_id), {})
	var tone := Visuals.parse_color(def.get("color"), BURST_FALLBACK_COLOR).lightened(0.2)
	var plain := not at.is_equal_approx(_fell_at)
	_fell_at = Vector3.INF
	if burst != null and plain:
		burst.global_position = at + Vector3.UP * 0.5
		burst.scale = Vector3.ONE
		burst.color = tone
		burst.restart()
	if plain:
		plasma.puff(at, tone, 0.55 + float(def.get("radius", 0.5)) * 1.1)
	if gold > 0:
		_show_gold(gold, at)


func _on_monster_fell(fate: StringName, at: Vector3, height: float, push: Vector3) -> void:
	_fell_at = at
	plasma.fell(fate, at, height, push)


## 리허설 (전투 시작, RehearsalStage): 치명타 · 처치 그림을 at 에 한 번씩 — 셰이더 준비와 큰 글자 모양 그리기를 미리 끝낸다.
## 게임 값(골드 · 처치 수 · 미션)은 이벤트가 아니라 여기 그림 함수만 불러 건드리지 않고, 글자는 띄운 즉시 걷는다
func rehearse(at: Vector3, monster_id: String) -> void:
	_on_monster_impact(at, Vector3.RIGHT, CRIT_TEXT_COLOR, true, 1.0)
	_on_monster_hit(at, 7.0, true)
	_on_monster_hit(at, 7.0, false)
	_on_monster_killed(monster_id, at, 1)
	_on_blow(at, Vector3.RIGHT, HIT_TEXT_COLOR, 2.0)
	foes.rehearse(at)
	towers.rehearse(at)
	plasma.rehearse(at)
	_put_away()


## 기술 하나의 그림
func rehearse_skill(at: Vector3, skill_id: String) -> void:
	_on_skill_charging(skill_id, 0.1)
	_on_skill_fired(skill_id, at, 2.0)
	_on_skill_pulsed(skill_id, at, 2.0, false)
	_on_skill_pulsed(skill_id, at, 2.0, true)
	_put_away()


func _put_away() -> void:
	_punch_cooldown = 0.0
	_heavy_this_frame = false
	_impacts_this_frame = 0
	kick.release(get_viewport().get_camera_3d())
	for i: int in _texts.size():
		_texts[i].visible = false
		_text_runs[i] = {}
	_shown_this_frame = 0
	_crits_this_frame = 0
	_kills_this_frame = 0


func _show_gold(gold: int, at: Vector3) -> void:
	_show_text("+%d" % gold, at + Vector3.UP * float(_cfg.get("text_height", 1.4)) * 0.6, GOLD_TEXT_COLOR, int(_cfg.get("gold_font", 46)), float(_cfg.get("hit_pop", 1.3)))


## 이번 프레임에 넘쳐서 다음 프레임에 합쳐 띄울 골드 (테스트)
func spilled_gold() -> int:
	return _spill_gold


## 타격 판정이 끝난 위치와 반경을 그대로 받아 표시한다.
func _on_skill_fired(skill_id: String, at: Vector3, radius: float) -> void:
	var hero := get_tree().get_first_node_in_group("players") as Player
	var lead := SkillRunner.lead(skill_id)
	var hue := skill_fx.cast(skill_id, at, radius, hero, lead)
	var resonant := SkillRunner.resonant_in(get_tree(), skill_id)
	var title := T.t("skill.resonance_name", [HeroSkills.skill_name(skill_id)]) if resonant else HeroSkills.skill_name(skill_id)
	_show_text(title, at + Vector3.UP * float(_cfg.get("text_height", 1.4)) * 1.3, RESONANCE_COLOR if resonant else hue,
			int(float(_cfg.get("skill_font", 50)) * (RESONANCE_FONT if resonant else 1.0)), float(_cfg.get("hit_pop", 1.3)))
	if resonant:
		skill_fx.flash(at, RESONANCE_COLOR, maxf(radius, 1.0) * 1.2)
		plasma.halo(at, maxf(radius, 1.0), RESONANCE_COLOR, 0.9 + lead, null)
	if not SKILL_FX.CAST.has(skill_id):
		return
	var spec: Array = SKILL_FX.CAST[skill_id]
	var tip := hero.cast_origin() if hero != null and hero.is_inside_tree() else at + Vector3.UP
	var reach := radius if radius > 0.0 else float(spec[3])
	plasma.cast(skill_id, at, reach, spec[1], hero, tip, lead)
	if lead <= 0.0:
		_impact(skill_id, at, radius, SkillRunner.main_pulse(skill_id) == 0, false)


## 수호석의 빛이 전장을 쓴다 (Showdown): 빛의 심판과 같은 빛이 수호석에서 솟고, 마물은 빛이 닿는 차례로 사라진다
func _on_stone_light() -> void:
	var stone := get_tree().get_first_node_in_group("circle") as Node3D
	if stone == null:
		return
	var hue := skill_fx.cast(STONE_LIGHT, stone.global_position, STONE_REACH)
	plasma.cast(STONE_LIGHT, stone.global_position, STONE_REACH, hue, null, stone.global_position + Vector3.UP * 2.0, 0.0)
	_impact(STONE_LIGHT, stone.global_position, STONE_REACH, true, false)


## 여러 번 나눠 때리는 스킬의 둘째 타격부터: 지면 충격파를 한 번 더 보내고 결정타면 크게 흔든다
func _on_skill_pulsed(skill_id: String, at: Vector3, radius: float, main: bool) -> void:
	if not SKILL_FX.CAST.has(skill_id):
		return
	var spec: Array = SKILL_FX.CAST[skill_id]
	plasma.pulse(skill_id, at, radius if radius > 0.0 else float(spec[3]), spec[1], get_tree().get_first_node_in_group("players") as Player, main)
	_impact(skill_id, at, radius, main, true)


## 스킬 타격 하나의 화면 반응. 무게(hero_skills.weight)만큼 흔들고 그 자리의 마법진이 한 번 밝게 탄다. 결정타는 섬광을 더한다.
## 바닥에 퍼져 나가는 고리는 그리지 않는다.
func _impact(skill_id: String, at: Vector3, radius: float, main: bool, echo: bool) -> void:
	var weight := SkillRunner.weight(skill_id)
	var hue := SKILL_FX.STYLE.color_of(skill_id)
	var reach := radius if radius > 0.0 else float(SKILL_FX.CAST[skill_id][3])
	kick.add(weight if main else weight * float((_cfg.get("shake", {}) as Dictionary).get("pulse", 0.5)))
	if main or echo:
		skill_fx.flare(at)
	if main:
		plasma.wash(skill_id, at, reach, hue)
		if not is_instance_valid(raid_dragon):
			kick.draw_in(maxf(weight, float(plasma.spec_of(skill_id).get("zoom", 0.0))), plasma.held(skill_id))
		if SKILL_FX.STYLE.INKED.has(int(SKILL_FX.CAST[skill_id][0])):
			plasma.light_cuts(at + _screen_up() * 0.7, 1.2 + reach * 0.35 * weight)
		else:
			skill_fx.flash(at + _screen_up() * 0.7, hue, 0.9 + reach * 0.55 * weight)


## 시전 준비: 용사 발밑에 마법진이 써지고 둘레의 빛이 무기 끝으로 모여든다. 표적에 떨어지는 기술(strike)은 작은 시전 마법진만
func _on_skill_charging(skill_id: String, lead: float) -> void:
	var hero := get_tree().get_first_node_in_group("players") as Player
	if hero == null or not SKILL_FX.CAST.has(skill_id):
		return
	var spec: Array = SKILL_FX.CAST[skill_id]
	var def: Dictionary = GameDB.skills.get(skill_id, {})
	var radius := float(def.get("radius", 0.0))
	var size := 1.85 if str(def.get("effect", "")) == "strike" else (radius if radius > 0.0 else float(spec[3]))
	if SkillRunner.resonant_in(get_tree(), skill_id):
		size *= float(GameDB.bal("hero_skills.resonance.reach", 1.0))
	skill_fx.charge(skill_id, hero, size, lead)
	plasma.charge(hero, spec[1], lead)
	plasma.darken(skill_id, hero.global_position, maxf(size, float(spec[3])), spec[1], lead)


## 둘레 사격: 흩어져 나가는 탄마다 불꽃 꼬리가 따라간다
func _on_volley(skill_id: String, origin: Vector3, count: int, gap: float, speed: float, reach: float) -> void:
	plasma.volley(origin, count, gap, speed, reach, SKILL_FX.STYLE.color_of(skill_id) if SKILL_FX.CAST.has(skill_id) else HIT_TEXT_COLOR,
			bool(plasma.spec_of(skill_id).get("star", false)))


## 마무리 일격이 나가는 순간: 무기 끝에서 표적까지 기운의 칼날 (근접) 또는 꼬리를 끄는 불덩이 (지팡이 · 완드)
func _on_finisher_fired(from: Vector3, to: Vector3, sec: float, hue: Color, melee: bool) -> void:
	plasma.finisher(from, to, sec, hue, melee)


## 온몸으로 베며 앞발을 구른 자리: 흙먼지와 잔돌이 튀고, 마무리 일격은 땅이 갈라진다
func _on_stomp(foot: Vector3, direction: Vector3, heavy: bool) -> void:
	plasma.stomp(foot, direction, heavy, not GameDB.FROST.species(stage_id, "slime").is_empty())


## 용사의 탄이 닿은 자리마다 불혀와 불티. 마무리 일격(power > 1)이면 날아간 방향으로 화면이 살짝 밀린다
func _on_blow(at: Vector3, direction: Vector3, hue: Color, power: float, tip := Vector3.INF) -> void:
	plasma.hit(at, direction, hue, power, tip)
	var heavy := power > 1.0
	var axis := _axis(direction)
	skill_fx.shock(at, hue, axis, 1.45 if heavy else 0.96, 0.30 if heavy else 0.21)
	if heavy:
		skill_fx.flash(at, hue, 1.12)
		if _heavy_this_frame:
			return
		_heavy_this_frame = true
	elif _punch_cooldown > 0.0:
		return
	_punch_cooldown = 0.075
	var shake: Dictionary = _cfg.get("shake", {})
	kick.add(float(shake.get("finisher", 0.0)) if heavy else 0.14, axis)


func reflect(at: Vector3, hue: Color, axis: Vector2) -> void:
	skill_fx.flash(at, hue, 1.86)
	skill_fx.shock(at, hue, axis, 2.28, 0.35)
	kick.add(0.57, axis)


func _axis(direction: Vector3) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector2(direction.x, -direction.z)
	return Vector2(direction.dot(cam.global_basis.x), direction.dot(cam.global_basis.y))


## 화면 위쪽 (월드). 카메라를 향한 효과를 그림의 가슴 높이에 놓는다
func _screen_up() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_basis.y if cam != null else Vector3.UP


func _show_text(text: String, from: Vector3, color: Color, font: int, pop: float, boss := false) -> void:
	if _texts.is_empty():
		return
	var i := _next_text % _texts.size()
	_next_text += 1
	var label := _texts[i]
	var cam := get_viewport().get_camera_3d()
	var unit := 40.0
	var anchor := Vector2.ZERO
	if cam != null and not cam.is_position_behind(from):
		anchor = cam.unproject_position(from)
		unit = clampf(anchor.distance_to(cam.unproject_position(from + cam.global_basis.y)), 36.0, 51.0)
	var px := maxi(TEXT_STEP, snappedi(font * float(_cfg.get("text_pixel", 0.012)) * unit, TEXT_STEP))
	label.text = text
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_constant_override("outline_size", maxi(5, roundi(px * 0.19)))
	label.add_theme_color_override("font_color", color)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	var rise := float(_cfg.get("text_rise", 1.1)) * unit
	var protected := _protected_bounds(cam)
	var span := label.size * maxf(1.0, pop)
	var path: Array[Rect2] = []
	for zone: Rect2 in protected:
		if zone.has_area():
			path.append(zone.grow_side(SIDE_BOTTOM, rise))
	var offset := Vector2.ZERO
	if boss and cam != null and is_instance_valid(raid_dragon):
		var feet := cam.unproject_position(raid_dragon.global_position)
		path.append(Rect2(feet - Vector2(3.2, 8.0) * unit, Vector2(6.4, 8.0) * unit))
	if is_instance_valid(raid_dragon) or get_viewport().get_visible_rect().grow(32.0).has_point(anchor):
		for j: int in _text_runs.size():
			if j != i and _texts[j].visible and _text_runs[j].has("track"):
				var track: Rect2 = _text_runs[j].track
				path.append(track.grow_side(SIDE_BOTTOM, rise))
		offset = _text_slot(anchor, span, rise, path, boss)
	_text_runs[i] = { "t": 0.0, "life": float(_cfg.get("text_sec", 0.7)), "from": from,
			"offset": offset, "rise": rise, "pop": pop, "boss": boss }
	_place_text(i, cam, 0.0, protected)


func _protected_bounds(cam: Camera3D) -> Array[Rect2]:
	var zones: Array[Rect2] = [_player_bounds(cam), _stone_bounds(cam)]
	if is_instance_valid(raid_dragon) and cam != null and raid_dragon.is_visible_in_tree() and not cam.is_position_behind(raid_dragon.global_position):
		var face := raid_dragon.head_point()
		var head := cam.unproject_position(face)
		var jaw := cam.unproject_position(raid_dragon.mouth_point())
		var chest := cam.unproject_position(raid_dragon.heart_point())
		var unit := cam.unproject_position(face + cam.global_basis.x).distance_to(head)
		var margin := Vector2(1.72, 1.35) * unit
		zones.append(Rect2(head - margin, margin * 2.0).expand(jaw + Vector2.DOWN * unit).expand(chest + Vector2.DOWN * unit))
	return zones


func _player_bounds(cam: Camera3D) -> Rect2:
	var hero := get_tree().get_first_node_in_group("players") as Player
	if hero == null or cam == null or cam.is_position_behind(hero.global_position):
		return Rect2()
	var head := cam.unproject_position(hero.head_bar_point(_hero_gap))
	var feet := cam.unproject_position(hero.global_position)
	var half_width := maxf(56.0, (feet.y - head.y) * 0.4)
	return Rect2(head - Vector2(half_width, 14), Vector2(half_width * 2.0, feet.y - head.y + 22.0))


## 카메라를 향한 나무에서 줄기 안의 수정만 보호해 가지와 뿌리 쪽에 숫자를 띄울 수 있게 한다.
func _stone_bounds(cam: Camera3D) -> Rect2:
	var circle := get_tree().get_first_node_in_group("circle") as MagicCircle
	if cam == null or circle == null:
		return Rect2()
	var stone := circle.get_node_or_null("GuardianStone") as Node3D
	if stone == null or not stone.is_visible_in_tree() or cam.is_position_behind(stone.global_position):
		return Rect2()
	var base := stone.global_position
	var up := cam.global_basis.y * MagicCircle.STONE_SIZE
	var height := MagicCircle.TREE_LIFT + 0.5 - MagicCircle.HEART.y
	var center := cam.unproject_position(base + up * height + cam.global_basis.x * MagicCircle.STONE_SIZE * (MagicCircle.HEART.x - 0.5))
	var span := MagicCircle.HEART_SPAN * cam.unproject_position(base).distance_to(cam.unproject_position(base + up))
	return Rect2(center - span * 0.5, span).grow(3.0)


## 한쪽을 피하다 다른 쪽을 침범하면 같은 방향으로 한 번 더 밀어낸다.
func _clear_path(box: Rect2, direction: Vector2, protected: Array[Rect2]) -> Rect2:
	for _pass_index: int in protected.size():
		var start := box.position
		for zone: Rect2 in protected:
			if not box.intersects(zone):
				continue
			if direction.x > 0.0:
				box.position.x = zone.end.x
			else:
				box.position.x = zone.position.x - box.size.x
		if box.position == start:
			break
	return box


## 같은 프레임의 공격도 숫자가 사라질 때까지 지나갈 영역을 예약한다.
func _text_slot(anchor: Vector2, span: Vector2, rise: float, path: Array[Rect2], boss: bool) -> Vector2:
	var area := get_viewport().get_visible_rect().grow(-6.0)
	var box := Rect2(anchor - span * 0.5, span).grow(7.0)
	var least := INF
	var best := Vector2.ZERO
	for row: int in TEXT_ROWS:
		var origin := box.position + Vector2.DOWN * row * (box.size.y + rise * 0.70)
		if boss and (row > 0 or (row < 0 and origin.y - rise < 190.0)):
			continue
		for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
			var slot := _clear_path(Rect2(origin, box.size), dir, path)
			var offset := slot.position - box.position
			var travel := slot.grow_side(SIDE_TOP, rise)
			var overflow := travel.get_area() - area.intersection(travel).get_area()
			var cost := offset.length_squared() + 500.0 * overflow
			if cost < least:
				best = offset
				least = cost
				if cost <= 0.01:
					return best
		if absf(origin.y - box.position.y) > best.length() and least < 100000.0:
			break
	return best


## 가까이 박힌 돌만 화면을 울린다: 먼 것은 소리와 빛으로만 안다
func _on_ground_shook(at: Vector3, force: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var off := Vector2(at.x - cam.global_position.x, at.z - cam.global_position.z + cam.global_position.y * 0.9)
		kick.add(force * clampf(1.25 - off.length() / 13.0, 0.0, 1.0), Vector2(off.x, 1.0))


func _on_player_hurt(hero: Player, loss: float, push: Vector3) -> void:
	var axis := _axis(push)
	kick.add(float((_cfg.get("shake", {}) as Dictionary).get("hurt", 0.0)), axis)
	var chest := hero.global_position + _screen_up() * 0.95
	skill_fx.flash(chest, HURT_COLOR, 0.88)
	skill_fx.shock(chest, HURT_COLOR, axis, 1.24, 0.24)
	plasma.hit(chest, push, HURT_COLOR, 0.5)
	if bool(Profile.setting("damage_numbers")):
		var left := axis.x <= 0.0
		if is_instance_valid(raid_dragon):
			left = hero.global_position.x > raid_dragon.global_position.x
		var at := hero.head_bar_point(0.0) + Vector3.RIGHT * (-1.36 if left else 1.36)
		_show_text("-%d" % maxi(1, roundi(loss)), at, HURT_COLOR, int(_cfg.get("hit_font", 40)), float(_cfg.get("hit_pop", 1.3)))


## 한꺼번에 맞아도 한 화면에 그릴 수 있는 막대만 표시한다. 용사와 수호석의 보석은 비워 둔다.
func _draw_marks() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var hero := get_tree().get_first_node_in_group("players") as Player
	var stone := _stone_bounds(cam)
	var used: Array[Rect2] = []
	if hero != null and not cam.is_position_behind(hero.global_position):
		used.append(_player_bounds(cam))
	var viewport := get_viewport().get_visible_rect()
	for monster: Monster in get_tree().get_nodes_in_group(Monster.WOUNDED_GROUP):
		if used.size() >= MAX_BARS:
			break
		if not monster.is_alive() or cam.is_position_behind(monster.global_position):
			continue
		var top := cam.unproject_position(monster.global_position + cam.global_basis.y * (monster.visual_height + 0.23))
		if not viewport.has_point(top):
			continue
		var span := Vector2(66, 10) if monster.elite else Vector2(43, 8)
		var box := Rect2((top - span * 0.5).round(), span)
		if box.intersects(stone) or _overlaps(box, used):
			continue
		used.append(box.grow(4.0))
		_draw_wound(box, monster)


func _overlaps(box: Rect2, used: Array[Rect2]) -> bool:
	for other: Rect2 in used:
		if box.intersects(other):
			return true
	return false


func _draw_wound(box: Rect2, monster: Monster) -> void:
	var age := monster.wound_age
	var alpha := 1.0 - smoothstep(Monster.WOUND_SEC * 0.74, Monster.WOUND_SEC, age)
	var ratio := clampf(monster.hp / maxf(0.01, monster.max_hp), 0.0, 1.0)
	var trail := lerpf(monster.previous_ratio, ratio, smoothstep(0.1, 0.42, age))
	var tone := CRIT_TEXT_COLOR if monster.elite else HURT_COLOR
	_overlay.draw_rect(box, Color(OUTLINE_COLOR, alpha))
	var fill := box.grow(-2.0)
	_overlay.draw_rect(Rect2(fill.position, fill.size * Vector2(trail, 1)), Color(HIT_TEXT_COLOR, alpha))
	_overlay.draw_rect(Rect2(fill.position, fill.size * Vector2(ratio, 1)), Color(tone, alpha))
	if monster.elite:
		for i: int in range(1, 4):
			var x := roundf(fill.position.x + fill.size.x * i * 0.25)
			_overlay.draw_line(Vector2(x, fill.position.y), Vector2(x, fill.end.y), Color(OUTLINE_COLOR, alpha * 0.77), 2.0)
