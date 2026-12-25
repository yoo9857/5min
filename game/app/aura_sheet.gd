## 「오로라」 창: 용사 오로라와 무기 오로라를 용의 비늘로 한 단계씩 올린다 (Aura). 어두운 용의 둥지에 선 용사가 지금 모습 또는 고른 단계의
## 불빛을 입어 보이고, 단계가 높을수록 둥지가 넓게 드러난다. 용사 탭 · 무기 탭의 오로라 단추가 연다. 처음 열 때 만든다
class_name AuraSheet
extends ColorRect

signal raid_requested

const Opt := preload("res://game/ui/option_skin.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const Medal := preload("res://game/app/aura_medal.gd")
const Rite := preload("res://game/app/aura_rite.gd")
const Row := preload("res://game/app/aura_row.gd")
const RaidRules := preload("res://game/net/raid_rules.gd")
const LAIR := preload("res://game/ui/lair_stage.gdshader")
const FIELD := "res://art/raid/guide_field.png"
## 그림에서 무대로 쓰는 곳: 왼쪽 위 · 폭 (높이는 무대 모양을 따른다)
const FIELD_AT := Vector2(0.235, 0.03)
const FIELD_WIDE := 0.53
const STAGE_HEIGHT := 506.0
const HERO := Vector2(330, 330)
const MEDAL := Vector2(116, 116)
const HEART := Vector2(0.5, 0.52)
## 발밑이 무대 바닥에서 떨어진 만큼
const GROUND := 142.0
const TOUR := [[Vector2(0, 1), false], [Vector2(-1, 0), true], [Vector2(1, 1), true]]
const TOUR_SEC := 2.6
const RING_SEC := 1.1
const REVEAL := 3.2
const HUES: Array = [[Color("ff9a45"), Color("ffc56b")], [Color("ffcf5c"), Color("fff0b8")], [Color("ffd98a"), Color("ff5a2e")]]

var hero := HeroPreview.new()
## 묶음 → 한 줄 (character · weapon)
var rows: Dictionary[String, Row] = {}
## 미리보기 메달: 지금 · 1 · 2 · 3단계
var looks: Array[Medal] = []
var purse := DragonPurse.new(DragonPurse.Look.FLAT)
var notice := Label.new()
var raid: Opt.Action
var _stage := ColorRect.new()
var _banner := Control.new()
var _rite := Rite.new()
var _lair := ShaderMaterial.new()
var _items: Dictionary[String, String] = {}
var _view := -1
var _waiting := false
## 오른 단계를 아직 보여 주지 않았다: 비늘이 다 스며들면 드러난다 (묶음 이름)
var _rising := ""
var _clock := 0.0
var _burst := 1.0
var _reach := 0.0
var _turn := 0
var _t := 0.0


func _ready() -> void:
	var box := Opt.mount(self, "aura", T.t("aura.title"))
	box.add_theme_constant_override("separation", 8)
	_stage.custom_minimum_size.y = STAGE_HEIGHT
	_stage.clip_contents = true
	_stage.material = _lair
	_stage.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_rite.skip())
	_lair.shader = LAIR
	_lair.set_shader_parameter("lair", load(FIELD) as Texture2D)
	_lair.set_shader_parameter("shade", MEDAL.y)
	box.add_child(_stage)
	hero.size = HERO
	hero.z_index = -AuraLight2D.BEHIND + 1
	_stage.add_child(hero)
	var front := hero.z_index + 20
	for part: Control in [purse, _rite, _banner]:
		part.z_index = front
		_stage.add_child(part)
	purse.position = Vector2(12, 12)
	purse.pressed.connect(raid_requested.emit)
	_rite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rite.struck.connect(_on_struck)
	_rite.bloomed.connect(_on_bloomed)
	_mount_banner()
	_stage.resized.connect(_fit)
	_mount_medals(front)
	for pool: String in Aura.POOLS:
		rows[pool] = Row.new(pool, _raise.bind(pool))
		box.add_child(rows[pool])
	raid = Opt.action("", 54)
	raid.pressed.connect(raid_requested.emit)
	box.add_child(raid)
	Profile.currency_changed.connect(func(_key: String, _amount: int) -> void: _refresh())
	Profile.server_state_applied.connect(_refresh)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_settle())


func _mount_medals(front: int) -> void:
	var tray := HBoxContainer.new()
	tray.add_theme_constant_override("separation", 0)
	tray.z_index = front
	ShopSkin.place(_stage, tray, 14, -MEDAL.y - 2, -14, -2, Rect2(0, 1, 1, 0))
	for i: int in Aura.max_step() + 1:
		var medal := Medal.new(i, MEDAL)
		medal.accessibility_name = T.t("aura.now") if i == 0 else T.t("aura.step", [i])
		medal.pressed.connect(func() -> void:
			_rite.skip()
			Sfx.play("pen_tick")
			_look(-1 if i == 0 else i))
		tray.add_child(medal)
		looks.append(medal)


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
	_banner.pivot_offset = _banner.size * 0.5
	var art := (_lair.get_shader_parameter("lair") as Texture2D).get_size()
	_lair.set_shader_parameter("crop", Vector4(FIELD_AT.x, FIELD_AT.y, FIELD_WIDE, FIELD_WIDE * art.x / art.y * room.y / maxf(1.0, room.x)))
	_lair.set_shader_parameter("ratio", room)
	_lair.set_shader_parameter("lair_heart", Vector2(room.x * 0.5, room.y - GROUND))


func _heart() -> Vector2:
	return hero.position + HERO * HEART


## 이 용사와 이 무기의 오로라를 보여 준다. 아직 하나도 없으면 끝 단계를 입혀 무엇이 되는지부터 보인다
func present(cls: String, weapon: String) -> void:
	_items = { "character": cls, "weapon": weapon }
	_waiting = false
	_rising = ""
	_reach = 0.0
	_burst = 1.0
	_banner.modulate.a = 0.0
	hero.show_hero(cls, weapon)
	looks[0].face = Row.Artwork.avatar(cls)
	_refresh()
	_look(-1 if _reached() > 0 else Aura.max_step())
	_refresh.call_deferred()


func _reached() -> int:
	return maxi(rows["character"].step, rows["weapon"].step)


## step = 입혀 볼 단계 (-1 = 지금 그대로)
func _look(step: int) -> void:
	_view = step
	hero.aura_view = Vector2i(step, step)
	hero._dress()
	_medals()


func _medals() -> void:
	for i: int in looks.size():
		looks[i].tell((-1 if i == 0 else i) == _view, i <= _reached())


## 무대가 밝아질 단계: 입어 보는 단계, 지금 모습이면 이 용사의 단계
func _grade() -> int:
	return _view if _view >= 0 else rows["character"].step


func _refresh() -> void:
	if _items.is_empty() or not is_visible_in_tree():
		return
	var left := RaidRules.clears_left(Profile.data["raid"], RaidRules.today(), GameDB.bal("boss", {}))
	raid.text = T.t("aura.raid", [left])
	raid.disabled = not DragonPurse.StoryShortcut.boss_unlocked()
	raid.queue_redraw()
	if _rising != "":
		return
	for pool: String in rows:
		rows[pool].tell(_items[pool], _waiting)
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
	hero.play_attack()
	looks[mini(rows[pool].step, looks.size() - 1)].stamp()
	rows[pool].beat()
	Sfx.play("gacha_legend")
	_show(T.t("aura.done", [rows[pool].step]))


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
	var goal := float(_grade())
	_reach = lerpf(_reach, goal, 1.0 - exp(-REVEAL * delta))
	_lair.set_shader_parameter("clock", _clock)
	_lair.set_shader_parameter("grade", maxf(1.0, goal))
	_lair.set_shader_parameter("lair_reach", _reach)
	_lair.set_shader_parameter("burst", _burst)
	_lair.set_shader_parameter("flash", maxf(0.0, 1.0 - _burst * 5.0) * 0.35 * Calm.light())
	_t -= delta
	if _t <= 0.0:
		_t = TOUR_SEC
		_turn = (_turn + 1) % TOUR.size()
		hero.travel(TOUR[_turn][0])
		if not bool(TOUR[_turn][1]):
			hero.travel(Vector2.ZERO)
