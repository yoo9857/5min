## 「신의 축복」 화면: 용사가 두르는 빛 — 몸 오로라 · 타격 축복 · 날개 … — 을 한 무대에서 고르고 입어 보고 올린다. 축복 목록은 Radiance.
## 화면 전체가 달빛 드는 성소다. 자리는 radiance_plan (가로 = 축복 · 용사 · 단계 판이 나란히, 세로 = 위아래로). 축복을 고르면 그 카드에서 빛줄기가 흘러들고
## 단계 판(radiance_panel)이 바뀐다. 단계를 누르면 무대의 용사가 입어 본다. 용사 탭 · 무기 탭의 [신의 축복] 이 연다. 처음 열 때 만든다
class_name AuraSheet
extends ColorRect

signal raid_requested

const Plate := preload("res://game/ui/gilt_plate.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const Ink := preload("res://game/app/radiance_ink.gd")
const Plan := preload("res://game/app/radiance_plan.gd")
const Board := preload("res://game/app/radiance_panel.gd")
const Gate := preload("res://game/app/radiance_gate.gd")
const Rite := preload("res://game/app/radiance_rite.gd")
const Hearth := preload("res://game/app/radiance_hearth.gd")
const Socket := preload("res://game/app/radiance_socket.gd")
const Links := preload("res://game/app/radiance_links.gd")
const Dawn := preload("res://game/app/radiance_dawn.gd")
const Target := preload("res://game/app/strike_target.gd")
const RaidRules := preload("res://game/net/raid_rules.gd")
const HALL := preload("res://game/ui/sanctum_stage.gdshader")
const SCENE := preload("res://art/gacha/summon_bg.jpg")
## 성소 그림의 한 폭: 바닥 문양의 가운데 높이 · 용사의 칸에 견준 폭 (가로 · 세로)
const ALTAR_AT := 0.722
const HALL_WIDE := Vector2(1.62, 1.95)
const HEART := Vector2(0.5, 0.52)
const RING_SEC := 1.1
const REVEAL := 3.2
const ENTER_SEC := 0.42
## 타격 축복을 맛보는 슬라임이 서는 자리 (발밑에서, 용사의 크기 1 일 때)
const TARGET_AT := Vector2(150, 6)
## 의식 동안 판과 카드가 옅어지는 몫 (가로 · 세로)
const ASIDE := Vector2(1.0, 0.74)

var hero := HeroPreview.new()
## 축복 카드들 (Radiance.slots 차례)
var sockets: Array[Socket] = []
var panel := Board.new()
var gate := Gate.new()
var purse := DragonPurse.new(["scales", "coins"])
var notice := Label.new()
## 고른 축복의 이름
var slot := ""
var close: Button
var plan: Plan
## 화면 전체. 가로 화면은 논리 높이가 세로와 같아 글자가 절반 크기로 보이므로 통째로 키운다
var _stage := Control.new()
var _room := ColorRect.new()
var _title := Control.new()
var _crest := Album.gilt("wings")
var _plaque := Control.new()
var _banner := Control.new()
var _links := Links.new()
var _rite := Rite.new()
var _dawn := Dawn.new()
var _hearth := Hearth.new()
var _target := Target.new()
var _hall := ShaderMaterial.new()
var _items: Dictionary[String, String] = {}
var _view := -1
var _waiting := false
## 오른 단계를 아직 보여 주지 않았다: 비늘이 다 스며들면 드러난다 (묶음 이름)
var _rising := ""
var _clock := 0.0
## 가로 화면에서 통째로 키운 만큼
var _grow := 1.0
var _staged := false
var _burst := 1.0
var _reach := 0.0
var _gild := 0.0
var _wake := 0.0
var _hush := 0.0
var _enter := 1.0
var _words := ""


func _ready() -> void:
	if theme == null and get_theme_default_font_size() != UiTheme.FONT_SIZE:
		theme = UiTheme.get_theme()
	color = Color("05081b")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hall.shader = HALL
	_hall.set_shader_parameter("hall", SCENE)
	_room.material = _hall
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_room)
	_stage.clip_contents = true
	_stage.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_dawn.finish()
			_rite.skip())
	add_child(_stage)
	hero.z_index = -AuraLight2D.BEHIND + 1
	for part: Control in [_links, _dawn.shaft, _rite.behind, _hearth.behind, hero, _hearth.front]:
		_stage.add_child(part)
	_hearth.front.z_index = hero.z_index + 18
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target.z_index = hero.z_index + 19
	_stage.add_child(_target)
	close = SideSkin.action("", 72)
	(close as SideSkin.Action).close = true
	close.tooltip_text = T.t("settings.close")
	close.accessibility_name = close.tooltip_text
	close.pressed.connect(hide)
	set_meta("side_close", close)
	for part: Control in [_rite, _plaque, gate, panel, _title, purse, close, _dawn, _banner]:
		part.z_index = hero.z_index + 20
		_stage.add_child(part)
	for part: Control in [_title, _plaque, _banner]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_title.draw.connect(_draw_title)
	_plaque.draw.connect(_draw_plaque)
	for part: Control in [_links, _rite, _rite.behind, _dawn, _dawn.shaft]:
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dawn.struck.connect(_on_dawn)
	_dawn.lit.connect(_on_lit)
	_rite.struck.connect(_on_struck)
	_rite.bloomed.connect(_on_bloomed)
	_rite.landed.connect(panel.beat)
	_mount_banner()
	purse.pressed.connect(raid_requested.emit)
	gate.pressed.connect(raid_requested.emit)
	panel.raise_requested.connect(_raise)
	panel.step_picked.connect(_on_step)
	panel.wing_picked.connect(func(id: String) -> void:
		panel.wing = id
		HeroWings.wear(id))
	panel.wear_requested.connect(func() -> void: HeroWings.wear("" if HeroWings.worn() == panel.wing else panel.wing))
	Profile.currency_changed.connect(func(_key: String, _amount: int) -> void: _refresh())
	Profile.server_state_applied.connect(_refresh)
	Events.wings_changed.connect(_on_wings)
	resized.connect(_fit)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_dawn.stop()
			_settle())
	_fit()


## 카드를 가진 축복에 맞춘다 (날개를 새로 받으면 늘어난다)
func _mount_sockets() -> void:
	var list := Radiance.slots()
	if sockets.size() == list.size():
		return
	for old: Socket in sockets:
		old.queue_free()
	sockets.clear()
	for each: Dictionary in list:
		var cell := Socket.new(each)
		cell.z_index = hero.z_index + 20
		cell.pressed.connect(func() -> void:
			if _rising == "":
				Sfx.play("pen_tick")
				pick(str(each["id"])))
		_stage.add_child(cell)
		_stage.move_child(cell, hero.get_index() + 1)
		sockets.append(cell)
	_fit()


## 축복을 고른다: 단계 판과 입어 보기가 그것으로 바뀐다. 아직 빛이 없으면 끝 단계를 입혀 무엇이 되는지부터 보인다
func pick(id: String) -> void:
	if not Radiance.slots().any(func(each: Dictionary) -> bool: return str(each["id"]) == id):
		id = str(Radiance.slots()[0]["id"])
	slot = id
	_links.surge()
	_look(-1 if not id in Aura.POOLS or _reached() > 0 else Aura.max_step())
	_refresh()


## 단계를 눌렀다: 입어 본다. 지금 단계이거나 보고 있던 단계를 다시 누르면 지금 모습으로
func _on_step(step: int) -> void:
	_rite.skip()
	Sfx.play("pen_tick")
	_look(-1 if step == _reached() or step == _view else step)
	_refresh()


func _on_wings(_id := "") -> void:
	if not is_visible_in_tree():
		return
	_links.surge()
	_refresh()


## 무대 위쪽의 알림 판
func _mount_banner() -> void:
	_banner.size = Vector2(500, 62)
	_banner.modulate.a = 0.0
	_banner.draw.connect(func() -> void: Plate.paint(_banner, "head", Rect2(Vector2.ZERO, _banner.size)))
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.clip_text = true
	notice.add_theme_color_override("font_color", Color("fff1c9"))
	notice.add_theme_color_override("font_outline_color", Color("2a1206"))
	notice.add_theme_constant_override("outline_size", 6)
	_banner.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	notice.offset_left = 40
	notice.offset_right = -40


func _fit() -> void:
	var view := size
	var wide := ScreenMode.landscape(self)
	var k := clampf(view.y / SideSkin.LOWEST, 1.0, SideSkin.GROW) if wide else 1.0
	var safe := SafeArea.margins(get_viewport())
	var room := view / k
	_grow = k
	_stage.size = room
	plan = Plan.new(room, wide, sockets.size(), Vector4(float(safe.left), float(safe.top), float(safe.right), float(safe.bottom)) / k)
	hero.position = plan.hero.position
	hero.size = plan.hero.size
	for pair: Array in [[_title, plan.title], [close, plan.close], [gate, plan.gate], [_plaque, plan.plaque]]:
		(pair[0] as Control).position = (pair[1] as Rect2).position
		(pair[0] as Control).size = (pair[1] as Rect2).size
	panel.lay(plan.panel, wide)
	_place_purse()
	var goals: Array[Vector2] = []
	_links.pairs.clear()
	for i: int in sockets.size():
		sockets[i].position = plan.cells[i].position
		sockets[i].size = plan.cells[i].size
		var to: Array = sockets[i].slot["to"]
		_links.pairs.append([sockets[i], hero.position + hero.size * Vector2(float(to[0]), float(to[1]))])
		goals.append(sockets[i].heart())
	var unit := hero.size.x / Plan.UNIT
	_target.scale = Vector2.ONE * unit
	_target.position = plan.foot + TARGET_AT * unit
	_dawn.aim(plan.foot, _heart(), goals)
	_rite.aim(plan.foot, hero.stature(), _target.position, _crown())
	_banner.position = Vector2(plan.foot.x - _banner.size.x * 0.5, plan.hero.position.y - 40.0)
	_banner.pivot_offset = _banner.size * 0.5
	_hearth.aim(plan.foot, hero.stature())
	_spread_hall(room, unit)
	_shoot()


## 성소의 그림을 깐다: 바닥 문양의 가운데가 발밑에 오고, 화면의 위아래를 다 덮는다 (4:3 가로 화면에서도).
## 세로 화면의 단계 판 뒤는 보이지 않으므로 그리지 않아 폰의 그래픽 칩을 아낀다
func _spread_hall(room: Vector2, unit: float) -> void:
	var shape := float(SCENE.get_height()) / SCENE.get_width()
	var tall := maxf(hero.size.x * (HALL_WIDE.x if plan.wide else HALL_WIDE.y) * shape, maxf(plan.foot.y / ALTAR_AT, (room.y - plan.foot.y) / (1.0 - ALTAR_AT)))
	var across := tall / shape
	_room.size = room if plan.wide else Vector2(room.x, plan.panel.position.y + 40.0)
	_hall.set_shader_parameter("hall_area", _room.size)
	_hall.set_shader_parameter("hall_floor", room.y)
	_hall.set_shader_parameter("hall_box", Vector4(plan.foot.x - across * 0.5, plan.foot.y - tall * ALTAR_AT, across, tall))
	_hall.set_shader_parameter("hall_altar", plan.foot)
	_hall.set_shader_parameter("hall_unit", unit)
	var low := plan.panel.position.y if plan.cells.is_empty() else plan.cells[0].position.y
	_hall.set_shader_parameter("hall_shade", Vector3(plan.gate.end.x, plan.panel.position.x, 0.0) if plan.wide else Vector3(0.0, 0.0, low))


## 판은 숫자의 길이만큼 왼쪽으로 늘어난다 (오른쪽 끝은 제자리)
func _place_purse() -> void:
	purse.size = purse.custom_minimum_size
	purse.position = Vector2(plan.purse.x - purse.size.x, plan.purse.y - purse.size.y * 0.5)


func _heart() -> Vector2:
	return hero.position + hero.size * HEART


func _draw_title() -> void:
	var tall := _title.size.y
	_title.draw_texture_rect(_crest, Rect2(0, tall * 0.5 - 34.0, 68, 68), false)
	var span := Ink.line(_title, T.t("radiance.title"), Rect2(80, 0, _title.size.x - 84.0, tall), 44, Color("ffe9b0"), 0.0, 9)
	Plate.fade(_title, Rect2(-20.0, tall - 6.0, span + 130.0, 3), Color("ffd977", 0.75))


## 발아래의 명판: 모든 축복이 함께 올리는 몫. 입어 보는 동안에는 미리보기라고 알린다
func _draw_plaque() -> void:
	var box := Rect2(Vector2.ZERO, _plaque.size)
	Plate.paint(_plaque, "head", box)
	Ink.line(_plaque, _words, box.grow_individual(-box.size.x * 0.20, 0, -box.size.x * 0.20, 0), roundi(box.size.y * 0.40), Color("bfe9ff") if is_trying() else Color("ffe9b0"), 0.5)


## 가진 단계가 아니라 입어 보는 모습인가
func is_trying() -> bool:
	return _view > 0 and _view != _reached()


## 이 용사와 이 무기의 빛을 보여 준다. at = 처음에 고를 축복 ("" = 보던 것)
func present(cls: String, weapon: String, at := "") -> void:
	_items = { "character": cls, Aura.STRIKE: Aura.SHARED }
	_waiting = false
	_rising = ""
	_reach = 0.0
	_burst = 1.0
	_banner.modulate.a = 0.0
	hero.show_hero(cls, weapon)
	_mount_sockets()
	_refresh()
	pick(at if at != "" else slot)
	hero.travel(Vector2.DOWN)
	hero.travel(Vector2.ZERO)
	_links.hide()
	for cell: Socket in sockets:
		cell.wait()
	hero.hold_wings(true)
	_dawn.start()
	_rite.rehearse()
	_enter = 0.0
	_wake = 0.0
	_slide()
	hero.modulate = _dawn.tint()


## 빛기둥이 용사에게 닿았다: 바닥 문양에 불이 번지고 접혀 있던 날개가 펼쳐진다
func _on_dawn() -> void:
	_burst = 0.0
	hero.hold_wings(false)
	if hero.aura != null:
		hero.aura.burst()
	if is_visible_in_tree():
		Sfx.play("land_holy_light")


func _on_lit(index: int) -> void:
	_links.show()
	sockets[index].arrive()
	if sockets[index].chosen:
		_links.surge()


func _reached() -> int:
	return Aura.step(slot, _items[slot]) if slot in Aura.POOLS else 0


## step = 입혀 볼 단계 (-1 = 지금 그대로). 날개는 입어 보기가 없다: 단 대로만 보인다 (떼었는데 보이면 뗀 줄 모른다)
func _look(step: int) -> void:
	_view = step
	hero.aura_view = step if slot == "character" else -1
	hero._dress()
	_target.tell(slot == Aura.STRIKE, step if step >= 0 else _reached())


## 몸 오로라의 단계 (입어 보는 단계가 있으면 그것으로)
func _body_step() -> int:
	return _view if _view >= 0 and slot == "character" else Aura.step("character", _items.get("character", ""))


func _refresh() -> void:
	if _items.is_empty() or not is_visible_in_tree() or _rising != "":
		return
	_mount_sockets()
	for cell: Socket in sockets:
		cell.tell(_items, str(cell.slot["id"]) == slot)
		if cell.chosen:
			panel.tell(cell.slot, _items, _waiting, _view)
	var left := RaidRules.clears_left(Profile.data["raid"], RaidRules.today(), GameDB.bal("boss", {}))
	gate.tell(left, DragonPurse.StoryShortcut.boss_unlocked(), slot in Aura.POOLS and Aura.check(slot, _items[slot]) == Aura.ERR_SCALES)
	purse.refresh()
	_place_purse()
	var all := Radiance.bonus(_items)
	_words = T.t("radiance.trial", [_view]) if is_trying() else T.t("radiance.total", ["%.1f" % all])
	_plaque.visible = is_trying() or all > 0.0
	_plaque.queue_redraw()


func _raise() -> void:
	if _waiting or _rising != "" or not slot in Aura.POOLS:
		return
	_waiting = true
	_rising = slot
	panel.button.disabled = true
	panel.button.queue_redraw()
	Backend.raise_aura(slot, _items[slot], _on_raised.bind(slot, _items[slot], Aura.scales(slot, _items[slot])))


func _on_raised(result: Dictionary, pool: String, id: String, spent: int) -> void:
	_waiting = false
	var why := str(result.get("error", ""))
	if why == Aura.OK and is_visible_in_tree() and _items.get(pool) == id:
		var next := Aura.step(pool, id)
		var here := _rite.get_global_transform().affine_inverse()
		_rite.start(next, pool == Aura.STRIKE, here * panel.purse_spot(), here * panel.seat_spot(next), spent,
				T.t("aura.%s_%d" % [pool, next]))
		return
	_rising = ""
	match why:
		Aura.OK:
			Events.aura_changed.emit()
		Aura.ERR_SCALES:
			_say(T.t("aura.short_scales", [maxi(1, Aura.scales(pool, id) - Profile.currency("scales"))]))
		Aura.ERR_COINS:
			_say(T.t("enhance.short_coins"))
		Aura.ERR_MAX, Aura.ERR_LOCKED:
			Sfx.play("deny")
		_:
			_say(NetText.error(why))
	_refresh()


func _on_struck(share: float) -> void:
	Sfx.play("pen_tick")
	if hero.aura != null and _rising != Aura.STRIKE:
		hero.aura.burst(0.35 + 0.5 * share)


## 비늘이 모두 스며들었다: 새 단계가 드러난다
func _on_bloomed() -> void:
	var pool := _rising
	_settle()
	if pool == "":
		return
	_look(-1)
	_refresh()
	if pool == Aura.STRIKE:
		_target.burst(_reached() >= Aura.max_step())
	elif hero.aura != null:
		hero.aura.burst()


## 연출이 끝났거나 창이 닫혔다: 미뤄 둔 새 단계를 온 화면에 알린다
func _settle() -> void:
	if _rising == "" or _waiting:
		return
	_rising = ""
	if not is_visible_in_tree():
		_rite.stop()
	Events.aura_changed.emit()
	_refresh()


func _say(text: String) -> void:
	Sfx.play("deny")
	_show(text)


func _show(text: String) -> void:
	notice.text = text
	BattlePage.fit_font(notice, [30, 27, 24, 21, 18, 16], Vector2(notice.size.x, 0.0))
	var fade := create_tween()
	fade.tween_property(_banner, "scale", Vector2.ONE, 0.32).from(Vector2.ONE * 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fade.parallel().tween_property(_banner, "modulate:a", 1.0, 0.14).from(0.0)
	fade.tween_property(_banner, "modulate:a", 0.0, 0.5).set_delay(1.8)


## 창이 열릴 때 단계 판과 이름이 미끄러져 들어온다
func _slide() -> void:
	var left := 1.0 - _enter
	var back := left * left * left
	panel.position = plan.panel.position + (Vector2(90, 0) if plan.wide else Vector2(0, 70)) * back
	gate.position = plan.gate.position + (Vector2(-70, 0) if plan.wide else Vector2(0, 70)) * back
	_title.position = plan.title.position + Vector2(-50, 0) * back
	for part: Control in [gate, _title]:
		part.modulate.a = 1.0 - left * left
	panel.recede(1.0 - left * left)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if _enter < 1.0:
		_enter = minf(1.0, _enter + delta / ENTER_SEC)
		_slide()
	_burst = minf(1.0, _burst + delta / RING_SEC)
	_perform()
	var dark := _dawn.is_dark()
	var body := _body_step()
	var ease_in := 1.0 - exp(-REVEAL * delta)
	_hearth.burn(delta, body, not dark and not _rite.is_playing() or _rite.is_over())
	_reach = lerpf(_reach, 0.0 if dark else float(body), ease_in)
	_wake = lerpf(_wake, 0.0 if dark else 1.0, ease_in)
	_gild = lerpf(_gild, 0.0 if dark else _share(), ease_in)
	_hush = lerpf(_hush, 1.0 if hero._wings != null else 0.0, ease_in)
	for pair: Array in [["clock", _clock], ["grade", maxf(1.0, body)], ["hall_reach", _reach], ["hall_wake", _wake], ["hall_gild", _gild], ["hall_hush", _hush], ["hall_fire", _rite.blaze()], ["hall_tone", _rite.tone()],
			["hall_burst", _burst], ["hall_flash", maxf(0.0, 1.0 - _burst * 5.0) * 0.35 * Calm.light()]]:
		_hall.set_shader_parameter(pair[0], pair[1])


## 이름이 뜨는 칸: 용사의 머리 위에 남은 자리
func _crown() -> Rect2:
	var low := plan.foot.y - hero.stature() * 1.08
	var top := maxf(plan.title.position.y + (6.0 if plan.wide else 10.0), low - 380.0)
	var wide := minf(660.0, _stage.size.x - 24.0)
	return Rect2(plan.foot.x - wide * 0.5, top, wide, low - top)


## 올리는 의식 동안: 용사가 떠오르고, 판과 카드가 물러나고, 화면이 다가간다
func _perform() -> void:
	hero.modulate = _dawn.tint() * _rite.tint()
	hero.gust(_rite.gust(), _rite.tone(), _clock)
	var playing := _rite.is_playing()
	if not playing and not _staged:
		return
	_staged = playing
	hero.position.y = plan.hero.position.y - _rite.lift() * hero.stature()
	if hero.aura != null:
		hero.aura.bow = minf(1.0, _rite.blaze())
	_target.brace(_rite.dread())
	var left := 1.0 - _rite.aside() * (ASIDE.x if plan.wide else ASIDE.y)
	for part: Control in [_plaque, gate, _title, purse, _links]:
		part.modulate.a = left
	if not plan.wide:
		_title.modulate.a = minf(left, 1.0 - _rite.named())
		purse.modulate.a = _title.modulate.a
	panel.recede(left)
	for cell: Socket in sockets:
		cell.recede(left)
	close.modulate.a = maxf(left, 0.5)
	_shoot()


## 화면이 용사에게 다가간다. 가로 화면에서는 용사가 가운데로 오도록 미끄러지고, 흔들려도 화면 밖이 보이지 않는다
func _shoot() -> void:
	var room := _stage.size
	var jolt := _rite.shake()
	var near := maxf(_rite.zoom(), 1.0 + 2.2 * jolt.length() / maxf(1.0, minf(room.x, room.y)))
	var eye := _heart()
	var at := eye * (1.0 - near)
	if plan.wide:
		at.x = lerpf(at.x, room.x * 0.5 - eye.x * near, _rite.pan())
	at = (at + jolt).clamp(room * (1.0 - near), Vector2.ZERO)
	_stage.scale = Vector2.ONE * _grow * near
	_stage.position = at * _grow


## 바닥 문양이 금빛으로 물드는 몫: 보고 있는 축복의 단계
func _share() -> float:
	if slot in Aura.POOLS:
		return float(_view if _view >= 0 else _reached()) / Aura.max_step()
	return 0.75 if HeroWings.worn() != "" else 0.0
