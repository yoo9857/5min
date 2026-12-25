## 「신의 축복」 창: 용사가 두르는 빛 — 몸 오로라 · 타격 축복 · 날개 … — 을 한 무대에서 고르고 입어 보고 올린다. 칸 목록은 Radiance.
## 어두운 용의 둥지에 선 용사 둘레에 칸들이 놓이고, 찬 칸에서 빛줄기가 흘러든다. 칸을 고르면 아래의 메달(1 ~ 3단계 입어 보기) · 날개 고르기와
## 그 칸의 줄(올리기 · 달기)이 바뀐다. 용사 탭 · 무기 탭의 진입칸이 연다. 처음 열 때 만든다
class_name AuraSheet
extends ColorRect

signal raid_requested

const Opt := preload("res://game/ui/option_skin.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const Medal := preload("res://game/app/aura_medal.gd")
const Rite := preload("res://game/app/aura_rite.gd")
const Row := preload("res://game/app/aura_row.gd")
const WingRow := preload("res://game/app/radiance_wings.gd")
const Socket := preload("res://game/app/radiance_socket.gd")
const Links := preload("res://game/app/radiance_links.gd")
const Dawn := preload("res://game/app/radiance_dawn.gd")
const Target := preload("res://game/app/strike_target.gd")
const RaidRules := preload("res://game/net/raid_rules.gd")
const LAIR := preload("res://game/ui/lair_stage.gdshader")
const FIELD := "res://art/raid/guide_field.png"
## 그림에서 무대로 쓰는 곳: 왼쪽 위 · 폭 (높이는 무대 모양을 따른다)
const FIELD_AT := Vector2(0.265, 0.0)
const FIELD_WIDE := 0.47
const STAGE_HEIGHT := 630.0
## 무대의 절반이 안 되게: 날개와 불빛이 칸에 가리지 않고 다 보여야 한다 (사용자 2026-12-25: 너무 가까워 잘 모르겠다)
const HERO := Vector2(276, 276)
const MEDAL := Vector2(116, 116)
const HEART := Vector2(0.5, 0.52)
## 발밑이 무대 바닥에서 떨어진 만큼
const GROUND := 186.0
## 무대 옆 칸의 한 변, 첫 칸의 높이 · 다음 칸까지, 무대 끝에서 떨어진 만큼
const CELL := 100.0
const CELL_TOP := 104.0
const CELL_STEP := 146.0
const CELL_IN := 14.0
const RING_SEC := 1.1
const REVEAL := 3.2
## 타격 축복을 맛보는 슬라임이 서는 자리 (무대 가운데 · 용사의 발밑에서)
const TARGET_AT := Vector2(158, 6)
const HUES: Array = [[Color("ff9a45"), Color("ffc56b")], [Color("ffcf5c"), Color("fff0b8")], [Color("ffd98a"), Color("ff5a2e")]]

var hero := HeroPreview.new()
## 오로라 묶음 → 그 칸의 줄 (character · strike). 고른 칸의 줄만 보인다
var rows: Dictionary[String, Row] = {}
var wing_row := WingRow.new()
## 무대 옆의 칸들 (Radiance.slots 차례)
var sockets: Array[Socket] = []
## 고른 칸의 이름
var slot := ""
## 날개를 고르는 칸들 (가진 날개마다 하나)
var plumes: Array[Socket] = []
## 미리보기 메달: 지금 · 1 · 2 · 3단계
var looks: Array[Medal] = []
var purse := DragonPurse.new()
var notice := Label.new()
var raid: Opt.Action
var _stage := ColorRect.new()
var _banner := Control.new()
var _links := Links.new()
var _tray := HBoxContainer.new()
var _wing_tray := HBoxContainer.new()
var _total := PanelContainer.new()
## 가진 단계가 아니라 입어 보는 모습일 때만 뜨는 표시 (3단계 미리보기)
var trial := PanelContainer.new()
var _trial_text := UiTheme.label("", 22, Color("ffe9b0"))
var _sum := UiTheme.label("", 19, Color("ffe08a"))
var _rite := Rite.new()
var _dawn := Dawn.new()
var _target := Target.new()
var _lair := ShaderMaterial.new()
var _items: Dictionary[String, String] = {}
var _view := -1
var _waiting := false
## 오른 단계를 아직 보여 주지 않았다: 비늘이 다 스며들면 드러난다 (묶음 이름)
var _rising := ""
var _clock := 0.0
var _burst := 1.0
var _reach := 0.0
var _hush := 0.0


func _ready() -> void:
	var box := Opt.mount(self, "aura", T.t("radiance.title"))
	box.add_theme_constant_override("separation", 8)
	_stage.custom_minimum_size.y = STAGE_HEIGHT
	_stage.clip_contents = true
	_stage.material = _lair
	_stage.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_dawn.finish()
			_rite.skip())
	_lair.shader = LAIR
	_lair.set_shader_parameter("lair", load(FIELD) as Texture2D)
	_lair.set_shader_parameter("shade", MEDAL.y)
	box.add_child(_stage)
	hero.size = HERO
	hero.z_index = -AuraLight2D.BEHIND + 1
	_links.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(_links)
	_stage.add_child(_dawn.shaft)
	_stage.add_child(hero)
	_target.z_index = hero.z_index + 19
	_stage.add_child(_target)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var front := hero.z_index + 20
	for part: Control in [purse, _total, trial, _rite, _dawn, _banner]:
		part.z_index = front
		_stage.add_child(part)
	purse.position = Vector2(12, 12)
	purse.pressed.connect(raid_requested.emit)
	_total.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.05, 0.14, 0.78), Color("dcbc82"), 2, 9, 18))
	_total.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_total.add_child(_sum)
	_total.resized.connect(_fit)
	trial.add_theme_stylebox_override("panel", UiTheme.box(Color(0.16, 0.07, 0.03, 0.86), Color("ffb45c"), 2, 7, 18))
	trial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trial.add_child(_trial_text)
	trial.resized.connect(_fit)
	for part: Control in [_rite, _dawn, _dawn.shaft]:
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dawn.struck.connect(_on_dawn)
	_dawn.lit.connect(_on_lit)
	_rite.struck.connect(_on_struck)
	_rite.bloomed.connect(_on_bloomed)
	_mount_banner()
	_stage.resized.connect(_fit)
	_mount_medals(front)
	for pool: String in Aura.POOLS:
		rows[pool] = Row.new(pool, _raise.bind(pool))
		box.add_child(rows[pool])
	box.add_child(wing_row)
	raid = Opt.action("", 54)
	raid.pressed.connect(raid_requested.emit)
	box.add_child(raid)
	Profile.currency_changed.connect(func(_key: String, _amount: int) -> void: _refresh())
	Profile.server_state_applied.connect(_refresh)
	Events.wings_changed.connect(_on_wings)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_dawn.stop()
			_settle())


func _mount_medals(front: int) -> void:
	for tray: HBoxContainer in [_tray, _wing_tray]:
		tray.add_theme_constant_override("separation", 0)
		tray.alignment = BoxContainer.ALIGNMENT_CENTER
		tray.z_index = front
		ShopSkin.place(_stage, tray, 14, -MEDAL.y - 2, -14, -2, Rect2(0, 1, 1, 0))
	for i: int in Aura.max_step() + 1:
		var medal := Medal.new(i, MEDAL)
		medal.accessibility_name = T.t("aura.now") if i == 0 else T.t("aura.step", [i])
		medal.pressed.connect(func() -> void:
			_rite.skip()
			Sfx.play("pen_tick")
			_look(-1 if i == 0 else i))
		_tray.add_child(medal)
		looks.append(medal)


## 칸과 날개 고르기를 가진 것에 맞춘다 (날개를 새로 받으면 늘어난다)
func _mount_sockets() -> void:
	var list := Radiance.slots()
	if sockets.size() != list.size():
		for old: Socket in sockets:
			old.queue_free()
		sockets.clear()
		for each: Dictionary in list:
			var cell := Socket.new(each, CELL, true)
			cell.z_index = hero.z_index + 20
			cell.pressed.connect(func() -> void:
				if _rising == "":
					Sfx.play("pen_tick")
					pick(str(each["id"])))
			_stage.add_child(cell)
			_stage.move_child(cell, hero.get_index() + 1)
			sockets.append(cell)
		_fit()
	if plumes.size() != HeroWings.owned().size():
		for old: Socket in plumes:
			old.queue_free()
		plumes.clear()
		for id: String in HeroWings.owned():
			var plume := Socket.new({ "id": "wings", "kind": Radiance.WINGS, "only": id }, 92.0)
			plume.accessibility_name = HeroWings.title(id)
			plume.pressed.connect(func() -> void:
				wing_row.wing = id
				HeroWings.wear(id))
			_wing_tray.add_child(plume)
			plumes.append(plume)


## 칸을 고른다: 아래의 줄과 입어 보기가 그 칸 것으로 바뀐다. 아직 빛이 없는 칸은 끝 단계를 입혀 무엇이 되는지부터 보인다
func pick(id: String) -> void:
	if not Radiance.slots().any(func(each: Dictionary) -> bool: return str(each["id"]) == id):
		id = str(Radiance.slots()[0]["id"])
	slot = id
	for pool: String in rows:
		rows[pool].visible = pool == id
	wing_row.visible = not rows.has(id)
	_tray.visible = rows.has(id)
	_wing_tray.visible = not rows.has(id)
	_links.surge()
	wing_row.tell()
	_look(-1 if not rows.has(id) or _reached() > 0 else Aura.max_step())
	_refresh()
	_refresh.call_deferred()


func _on_wings(_id := "") -> void:
	if not is_visible_in_tree():
		return
	_links.surge()
	_refresh()


## 무대 위쪽의 알림 판
func _mount_banner() -> void:
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_left = 92
	_banner.offset_right = -92
	_banner.offset_top = 48
	_banner.offset_bottom = 106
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
	var room := _stage.size
	hero.position = Vector2((room.x - HERO.x) * 0.5, room.y - HERO.y - GROUND + 6.0)
	_total.position = Vector2(room.x - _total.size.x - 12.0, 12.0)
	trial.position = Vector2((room.x - trial.size.x) * 0.5, room.y - MEDAL.y - trial.size.y - 12.0)
	_links.pairs.clear()
	for i: int in sockets.size():
		sockets[i].position = Vector2(CELL_IN if i % 2 == 0 else room.x - CELL - CELL_IN, CELL_TOP + floorf(i * 0.5) * CELL_STEP)
		var to: Array = sockets[i].slot["to"]
		_links.pairs.append([sockets[i], hero.position + HERO * Vector2(float(to[0]), float(to[1]))])
	var goals: Array[Vector2] = []
	for cell: Socket in sockets:
		goals.append(cell.heart())
	_target.position = Vector2(room.x * 0.5, room.y - GROUND) + TARGET_AT
	_dawn.aim(Vector2(room.x * 0.5, room.y - GROUND), _heart(), goals)
	_banner.pivot_offset = _banner.size * 0.5
	var art := (_lair.get_shader_parameter("lair") as Texture2D).get_size()
	_lair.set_shader_parameter("crop", Vector4(FIELD_AT.x, FIELD_AT.y, FIELD_WIDE, FIELD_WIDE * art.x / art.y * room.y / maxf(1.0, room.x)))
	_lair.set_shader_parameter("ratio", room)
	_lair.set_shader_parameter("lair_heart", Vector2(room.x * 0.5, room.y - GROUND))


func _heart() -> Vector2:
	return hero.position + HERO * HEART


## 이 용사와 이 무기의 빛을 보여 준다. at = 처음에 고를 칸 ("" = 보던 칸)
func present(cls: String, weapon: String, at := "") -> void:
	_items = { "character": cls, Aura.STRIKE: Aura.SHARED }
	_waiting = false
	_rising = ""
	_reach = 0.0
	_burst = 1.0
	_banner.modulate.a = 0.0
	hero.show_hero(cls, weapon)
	looks[0].face = Row.Artwork.avatar(cls)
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
	return rows[slot].step if rows.has(slot) else 0


## step = 입혀 볼 단계 (-1 = 지금 그대로). 날개는 입어 보기가 없다: 단 대로만 보인다 (떼었는데 보이면 뗀 줄 모른다)
func _look(step: int) -> void:
	_view = step
	hero.aura_view = step if slot == "character" else -1
	hero._dress()
	trial.visible = step > 0 and step != _reached()
	_target.tell(slot == Aura.STRIKE, step if step >= 0 else _reached())
	_trial_text.text = T.t("radiance.trial", [step])
	trial.reset_size()
	_medals()


func _medals() -> void:
	for i: int in looks.size():
		looks[i].tell((-1 if i == 0 else i) == _view, i <= _reached())


## 무대를 밝히는 빛: x = 닿는 거리 · y = 빛의 색 (몸 오로라의 단계, 입어 보는 단계가 있으면 그것으로)
func _glow() -> Vector2:
	var body := _view if _view >= 0 and slot == "character" else rows["character"].step
	return Vector2(maxf(body, 0.35), maxf(1.0, body))


func _refresh() -> void:
	if _items.is_empty() or not is_visible_in_tree():
		return
	var left := RaidRules.clears_left(Profile.data["raid"], RaidRules.today(), GameDB.bal("boss", {}))
	raid.text = T.t("aura.raid", [left])
	raid.disabled = not DragonPurse.StoryShortcut.boss_unlocked()
	raid.queue_redraw()
	if _rising != "":
		return
	_mount_sockets()
	for pool: String in rows:
		rows[pool].tell(_items[pool], _waiting)
	wing_row.tell()
	for cell: Socket in sockets:
		cell.tell(_items, str(cell.slot["id"]) == slot)
	for plume: Socket in plumes:
		plume.tell({}, str(plume.slot["only"]) == HeroWings.worn())
	var all := Radiance.bonus(_items)
	_total.visible = all > 0.0
	_sum.text = T.t("radiance.total", ["%.1f" % all])
	_medals()


func _raise(pool: String) -> void:
	if _waiting or _rising != "":
		return
	_waiting = true
	_rising = pool
	for each: Row in rows.values():
		each.button.disabled = true
		each.button.queue_redraw()
	Backend.raise_aura(pool, _items[pool], _on_raised.bind(pool, _items[pool], Aura.scales(pool, _items[pool])))


func _on_raised(result: Dictionary, pool: String, id: String, spent: int) -> void:
	_waiting = false
	var why := str(result.get("error", ""))
	if why == Aura.OK and is_visible_in_tree() and _items.get(pool) == id:
		var hues: Array[Color] = []
		hues.assign(HUES[clampi(Aura.step(pool, id), 1, HUES.size()) - 1])
		Sfx.play("gacha_charge")
		_rite.start(_rite.get_global_transform().affine_inverse() * rows[pool].purse_spot(), _heart(), spent, hues)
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
	if hero.aura != null:
		hero.aura.burst(0.35 + 0.5 * share)


## 비늘이 모두 스며들었다: 새 단계가 드러난다
func _on_bloomed() -> void:
	var pool := _rising
	_settle()
	if pool == "":
		return
	_look(-1)
	_burst = 0.0
	if hero.aura != null:
		hero.aura.burst()
	looks[mini(rows[pool].step, looks.size() - 1)].stamp()
	rows[pool].beat()
	Sfx.play("gacha_legend")
	if pool == Aura.STRIKE:
		_target.burst()
	_show(T.t("aura.done_strike" if pool == Aura.STRIKE else "aura.done", [rows[pool].step]))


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


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_burst = minf(1.0, _burst + delta / RING_SEC)
	hero.modulate = _dawn.tint()
	var glow := Vector2(0.0, _glow().y) if _dawn.is_dark() else _glow()
	_reach = lerpf(_reach, glow.x, 1.0 - exp(-REVEAL * delta))
	_lair.set_shader_parameter("clock", _clock)
	_lair.set_shader_parameter("grade", glow.y)
	_lair.set_shader_parameter("lair_reach", _reach)
	_hush = lerpf(_hush, 1.0 if hero._wings != null else 0.0, 1.0 - exp(-REVEAL * delta))
	_lair.set_shader_parameter("hush", _hush)
	_lair.set_shader_parameter("burst", _burst)
	_lair.set_shader_parameter("flash", maxf(0.0, 1.0 - _burst * 5.0) * 0.35 * Calm.light())
