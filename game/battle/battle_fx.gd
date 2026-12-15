## 전투 연출 층. 피해 숫자와 체력은 전장의 좌표를 화면에 투영해 HUD 밑 한 층에서 그린다.
## 글자 · 파편은 미리 만들어 둔 것을 돌려 쓴다 (모자라면 가장 오래된 것부터). 수치는 balance.json 의 fx.
class_name BattleFx
extends Node3D

const GOLD_TEXT_COLOR := Color("ffdc55")
const HIT_TEXT_COLOR := Color("fff7df")
const CRIT_TEXT_COLOR := Color("ff983c")
const HURT_COLOR := Color("ff6057")
const OUTLINE_COLOR := Color("291722")
const BURST_FALLBACK_COLOR := Color(0.9, 0.9, 0.85)
const HURT_SEC := 0.28
const MAX_BARS := 14
const LABEL_OFFSETS := [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(1, -1), Vector2(-1, -1), Vector2(0, -2)]

## 자동 스킬 이름 · 빛 색
const SKILL_COLOR := Color(0.55, 0.95, 1.0)
var _overlay := Node2D.new()
var _texts: Array[Label] = []
var _text_runs: Array[Dictionary] = []
var _next_text := 0
var _bursts: Array[CPUParticles3D] = []
var _next_burst := 0
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _last_hp := 0.0
var _last_max := 0.0
var _hurt := 0.0
var _hero_gap := 0.3
var _showing_marks := false
## 이번 프레임에 띄운 피해 숫자 수 (한 프레임에 너무 많이 뜨지 않게)
var _shown_this_frame := 0
## 이번 프레임에 띄운 치명타 숫자 수. 치명타는 보통 숫자 한도와 따로 세어 밀리지 않지만, 범위 스킬이 수십 마리에 치명타를 내면
## 글자 배치가 프레임을 멈추므로 (치명타 30개 = 이 PC 에서 8ms) 따로 한도를 둔다
var _crits_this_frame := 0
## 이번 프레임에 파편 · 골드 글자를 띄운 쓰러짐 수. 넘친 쓰러짐의 골드는 _spill_gold 에 모아 다음 프레임에 한 줄로
var _kills_this_frame := 0
var _spill_gold := 0
var _spill_at := Vector3.ZERO


func _ready() -> void:
	_cfg = GameDB.bal("fx", {})
	_hero_gap = float(GameDB.bal("ui.head_bar_gap", _hero_gap))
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
	Events.monster_killed.connect(_on_monster_killed)
	Events.hero_skill_fired.connect(_on_skill_fired)
	Events.player_hp_changed.connect(_on_player_hp)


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
	_shown_this_frame = 0
	_crits_this_frame = 0
	_kills_this_frame = 0
	if _spill_gold > 0:
		_show_gold(_spill_gold, _spill_at)
		_spill_gold = 0
	_hurt = maxf(0.0, _hurt - delta)
	var marks := _hurt > 0.0 or get_tree().has_group(Monster.WOUNDED_GROUP)
	if marks or _showing_marks:
		_overlay.queue_redraw()
	_showing_marks = marks
	var cam := get_viewport().get_camera_3d()
	var protected: Array[Rect2] = [_player_bounds(cam), _stone_bounds(cam)]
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
	var overlap := 0.0
	for zone: Rect2 in protected:
		overlap = maxf(overlap, zone.intersection(bounds).get_area())
	if overlap > 0.0:
		label.modulate.a *= 1.0 - smoothstep(0.0, 0.55, overlap / bounds.get_area())


func finish() -> void:
	_overlay.hide()


## 지금 떠 있는 글자 수 (테스트 · 검증용)
func shown_texts() -> int:
	var n := 0
	for run: Dictionary in _text_runs:
		if not run.is_empty():
			n += 1
	return n


func _on_monster_hit(at: Vector3, amount: float, crit: bool) -> void:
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
	_show_text(str(maxi(1, roundi(amount))) + ("!" if crit else ""), from, CRIT_TEXT_COLOR if crit else HIT_TEXT_COLOR,
			int(_cfg.get("crit_font", 64)) if crit else int(_cfg.get("hit_font", 40)), float(_cfg.get("crit_pop", 1.8)) if crit else float(_cfg.get("hit_pop", 1.3)))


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
	if burst != null:
		burst.global_position = at + Vector3.UP * 0.5
		burst.scale = Vector3.ONE
		burst.color = Visuals.parse_color(GameDB.monsters.get(monster_id, {}).get("color"), BURST_FALLBACK_COLOR).lightened(0.2)
		burst.restart()
	if gold > 0:
		_show_gold(gold, at)


func _show_gold(gold: int, at: Vector3) -> void:
	_show_text("+%d" % gold, at + Vector3.UP * float(_cfg.get("text_height", 1.4)) * 0.6, GOLD_TEXT_COLOR, int(_cfg.get("gold_font", 46)), float(_cfg.get("hit_pop", 1.3)))


## 이번 프레임에 넘쳐서 다음 프레임에 합쳐 띄울 골드 (테스트)
func spilled_gold() -> int:
	return _spill_gold


## 자동 스킬: 그 자리에서 빛 조각이 터지고 스킬 이름이 떠오른다
func _on_skill_fired(skill_id: String, at: Vector3, radius: float) -> void:
	var burst := _bursts[_next_burst % _bursts.size()] if not _bursts.is_empty() else null
	_next_burst += 1
	if burst != null:
		burst.global_position = at + Vector3.UP * 0.4
		burst.color = SKILL_COLOR
		burst.scale = Vector3.ONE * clampf(radius * 0.5, 1.0, 3.0)
		burst.restart()
	_show_text(HeroSkills.skill_name(skill_id), at + Vector3.UP * float(_cfg.get("text_height", 1.4)) * 1.3, SKILL_COLOR,
			int(_cfg.get("skill_font", 50)), float(_cfg.get("hit_pop", 1.3)))


func _show_text(text: String, from: Vector3, color: Color, font: int, pop: float) -> void:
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
	var px := maxi(1, roundi(font * float(_cfg.get("text_pixel", 0.012)) * unit))
	label.text = text
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_constant_override("outline_size", maxi(5, roundi(px * 0.19)))
	label.add_theme_color_override("font_color", color)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	var rise := float(_cfg.get("text_rise", 1.1)) * unit
	var protected: Array[Rect2] = [_player_bounds(cam), _stone_bounds(cam)]
	var span := label.size * maxf(1.0, pop)
	var path: Array[Rect2] = []
	for zone: Rect2 in protected:
		if zone.has_area():
			path.append(zone.grow_side(SIDE_BOTTOM, rise))
	var offset := _open_slot(anchor, span, i, path)
	_text_runs[i] = { "t": 0.0, "life": float(_cfg.get("text_sec", 0.7)), "from": from,
			"offset": offset, "rise": rise, "pop": pop }
	_place_text(i, cam, 0.0, protected)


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
			elif direction.x < 0.0:
				box.position.x = zone.position.x - box.size.x
			else:
				box.position.y = zone.position.y - box.size.y
		if box.position == start:
			break
	return box


## 뜨는 순간 한 번만 빈자리를 정한다. 위로 떠오르는 동안 옆자리로 튀지 않는다.
func _open_slot(anchor: Vector2, span: Vector2, skip: int, protected: Array[Rect2]) -> Vector2:
	var area := get_viewport().get_visible_rect()
	var bounds := Rect2(anchor - span * 0.5, span).grow(4.0)
	if not area.grow(32.0).has_point(anchor):
		return Vector2.ZERO
	var best := Vector2.ZERO
	var least := INF
	for direction: Vector2 in LABEL_OFFSETS:
		var offset := direction * bounds.size.max(Vector2(41, 32))
		var box := _clear_path(Rect2(bounds.position + offset, bounds.size), direction, protected)
		offset = box.position - bounds.position
		var cost := box.get_area() - area.intersection(box).get_area() + offset.length_squared() * 0.04
		for j: int in _text_runs.size():
			if j == skip or _text_runs[j].is_empty() or not _texts[j].visible:
				continue
			var other: Rect2 = _text_runs[j]["bounds"]
			cost += box.intersection(other).get_area()
		if cost < least:
			best = offset
			least = cost
		if cost <= 0.0:
			break
	return best


func _on_player_hp(current: float, maximum: float) -> void:
	var loss := _last_hp - current if is_equal_approx(_last_max, maximum) else 0.0
	_last_hp = current
	_last_max = maximum
	if loss <= 0.0:
		return
	_hurt = HURT_SEC
	var hero := get_tree().get_first_node_in_group("players") as Player
	if hero != null and bool(Profile.setting("damage_numbers")):
		var at := hero.head_bar_point(0.0) + Vector3.RIGHT * 1.36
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
		var head := cam.unproject_position(hero.head_bar_point(_hero_gap))
		used.append(_player_bounds(cam))
		if _hurt > 0.0:
			var feet := cam.unproject_position(hero.global_position)
			var center := feet.lerp(head, 0.45)
			var t := 1.0 - _hurt / HURT_SEC
			var radius := head.distance_to(feet) * (0.44 + 0.19 * t)
			for angle: float in [0.0, PI]:
				_overlay.draw_arc(center, radius, angle - 0.88, angle + 0.88, 13, Color(HURT_COLOR, 1.0 - t), 6.0 * (1.0 - t) + 1.0, true)
				_overlay.draw_arc(center, radius - 3.0, angle - 0.64, angle + 0.64, 10, Color(HIT_TEXT_COLOR, 1.0 - t), 2.0, true)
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
	if monster.critical_hit and age < 0.24:
		var k := age / 0.24
		var point := box.get_center() + Vector2.DOWN * box.size.x * 0.68
		for i: int in 6:
			var ray := Vector2.from_angle(TAU * i / 6.0 + 0.28)
			_overlay.draw_line(point + ray * k * 31.0, point + ray * (22.0 + k * 14.0), Color(GOLD_TEXT_COLOR, 1.0 - k), 4.0, true)
