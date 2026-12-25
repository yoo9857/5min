## 무기 · 용사 상세 판에 같이 쓰는 "강화 · 스킬" 상자: 스킬 세 줄(종류 딱지 · 이름 · 설명, 아직 안 열린 것은 흐리게 "+N 강화에서 열림")
## + [강화] 단추(값 · 재화 그림 · 필요한 중복). show_item(묶음, id) 로 채우고, 강화하면 enhanced(묶음, id, 새 단계).
## 정보라 양피지 판 글자색(panel_label)을 쓰고, 단추는 실행이라 금 단추 (로비 테두리 규칙).
class_name LoadoutBox
extends VBoxContainer

signal enhance_started(item: String)
signal materials_short(item: String, reason: String)
signal enhanced(pool: String, item: String, level: int)
signal notice_requested(text: String)

const CollectionPrice := preload("res://game/ui/collection_price.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const ROW_HEIGHT := 30.0
const TAG_FONT := 14
const NAME_FONT := 19
const DESC_FONT := 15
## 설명이 줄에 안 들어가면 이 크기까지 줄인다 (그래도 길면 자른다, 전체는 툴팁)
const DESC_SIZES: Array[int] = [15, 14, 13, 12]
const BUTTON_HEIGHT := 70.0
const KIND_COLORS := { "passive": Color(0.55, 0.8, 1.0), "auto": Color(1.0, 0.78, 0.35) }
const DIM := 0.45

var enhance_button: Button
## 도감은 스킬을 독립된 탭에 표시하고 강화 요청과 비용 표시만 공유한다.
var collection_mode := false
var _waiting := false
var _pool := ""
var _item := ""
var _rows: VBoxContainer
var _price: CollectionPrice
var _face: Dictionary = {}
## 스킬 설명 글자 (줄 너비에 맞춰 글자 크기를 줄인다) · 마지막으로 맞춘 상자 너비
var _descs: Array[Label] = []
var _fit_width := -1.0


func _ready() -> void:
	set_process(false)
	resized.connect(func() -> void:
		if not is_equal_approx(size.x, _fit_width):
			set_process(true))
	add_theme_constant_override("separation", 6)
	_rows = VBoxContainer.new()
	_rows.visible = not collection_mode
	_rows.add_theme_constant_override("separation", 2)
	add_child(_rows)
	enhance_button = LobbyButton.new() if collection_mode else UiTheme.button("", BUTTON_HEIGHT)
	enhance_button.focus_mode = Control.FOCUS_NONE
	enhance_button.pressed.connect(_on_enhance)
	add_child(enhance_button)
	if collection_mode:
		enhance_button.custom_minimum_size.y = 90
		_price = CollectionPrice.new()
		ShopSkin.place(enhance_button, _price, 16, 0, -17, -2)
		_face = { "title": _price.title, "cost": _price.cost, "dupes": _price.dupes }
		Profile.currency_changed.connect(_on_currency)
	else:
		_face = GachaPage.price_face(enhance_button, true)


func print_price(on: bool) -> void:
	if _price != null and _price.paper != on:
		_price.print_on(on)
		if _item != "":
			show_item(_pool, _item)


func _on_currency(key: String, _amount: int) -> void:
	if key in ["coins", "claws"] and not _waiting and is_visible_in_tree():
		refresh()


func show_item(pool: String, item: String) -> void:
	_pool = pool
	_item = item
	refresh()


func refresh() -> void:
	if _rows == null or _item == "":
		return
	var level := Enhance.level(_pool, _item)
	if collection_mode:
		enhance_button.disabled = _waiting or not Profile.has(_pool, _item) or level >= Enhance.max_level()
		_price.display(enhance_button, _item, level, _pool)
		return
	for old: Node in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	_descs.clear()
	_fit_width = -1.0
	set_process(true)
	var owner_def: Dictionary = GameDB.weapons.get(_item, {}) if _pool == "weapon" else GameDB.classes.get(_item, {})
	for s: Dictionary in HeroSkills.of(owner_def, level):
		_rows.add_child(_skill_row(s))
	if level >= Enhance.max_level():
		GachaPage.set_price(_face, T.t("enhance.max"), T.t("enhance.level", [level]), "", UiTheme.INK)
		enhance_button.disabled = true
		return
	var dupes := Enhance.dupes_needed(_pool, _item)
	var title := "%s  %s → %s" % [T.t("enhance.button"), T.t("enhance.level", [level]), T.t("enhance.level", [level + 1])]
	var cost := str(Enhance.cost(_pool, _item))
	if dupes > 0:
		cost = "%s · %s" % [cost, T.t("enhance.need_dupe", [dupes])]
	var why := Enhance.check(_pool, _item)
	var tone := UiTheme.INK if why == Enhance.OK else UiTheme.DANGER.darkened(0.4)
	GachaPage.set_price(_face, title, cost, "coins", tone)
	enhance_button.disabled = _waiting or why == Enhance.ERR_LOCKED


## 설명 글자 크기 맞추기: 배치가 끝난 다음 프레임에 한 번만 (글자 크기가 배치를 바꿔도 다시 부르지 않으므로 되먹임이 없다).
## 상자 너비가 바뀌었을 때만 다시 (resized → set_process)
func _process(_delta: float) -> void:
	set_process(false)
	_fit_width = size.x
	for desc: Label in _descs:
		if is_instance_valid(desc) and desc.size.x > 0.0:
			BattlePage.fit_font(desc, DESC_SIZES, Vector2(desc.size.x, 0.0))


## [강화]: Backend 에 요청하고 돌아오면 결과 (기다리는 동안 단추를 잠근다)
func _on_enhance() -> void:
	if _waiting:
		return
	_waiting = true
	enhance_button.disabled = true
	if collection_mode:
		enhance_started.emit(_item)
		refresh()
	Backend.enhance(_pool, _item, _on_enhanced.bind(_pool, _item))


func _on_enhanced(result: Dictionary, pool: String, item: String) -> void:
	_waiting = false
	var why := str(result.get("error", ""))
	match why:
		Enhance.OK:
			Sfx.play("supply")
			if not collection_mode:
				if pool == _pool and item == _item:
					_pop()
				notice_requested.emit(T.t("enhance.done", [Enhance.level(pool, item)]))
			enhanced.emit(pool, item, Enhance.level(pool, item))
		Enhance.ERR_COINS, Enhance.ERR_DUPES, Enhance.ERR_CLAWS:
			Sfx.play("deny")
			if collection_mode:
				materials_short.emit(item, why)
			else:
				notice_requested.emit(Enhance.claws_text(pool, item) if why == Enhance.ERR_CLAWS else T.t("enhance.short_coins" if why == Enhance.ERR_COINS else "enhance.short_dupes"))
		Enhance.ERR_MAX, Enhance.ERR_LOCKED:
			Sfx.play("deny")
		_:
			Sfx.play("deny")
			notice_requested.emit(NetText.error(why))
	refresh()


func _skill_row(s: Dictionary) -> Control:
	var def: Dictionary = s["def"]
	var kind := str(def.get("kind", "auto"))
	var open := bool(s["open"])
	var line := HBoxContainer.new()
	line.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	line.add_theme_constant_override("separation", 6)
	line.modulate.a = 1.0 if open else DIM
	var icon := SkillArt.view(ROW_HEIGHT)
	SkillArt.show_in(icon, str(s["id"]), true)
	line.add_child(icon)
	var tag :=UiTheme.label(" %s " % T.t("skill.kind." + kind), TAG_FONT, UiTheme.INK)
	tag.add_theme_stylebox_override("normal", UiTheme.box(KIND_COLORS.get(kind, Color.WHITE), UiTheme.INK, 2, 2, 8))
	tag.add_theme_constant_override("outline_size", 0)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(tag)
	var title := UiTheme.panel_label(HeroSkills.skill_name(str(s["id"])), NAME_FONT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.add_child(title)
	var desc := UiTheme.panel_label(HeroSkills.skill_desc(str(s["id"])) if open else T.t("skill.locked", [int(s["unlock"])]), DESC_FONT, "dim")
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.clip_text = true
	_descs.append(desc)
	line.add_child(desc)
	line.tooltip_text = HeroSkills.skill_desc(str(s["id"]))
	return line


func _pop() -> void:
	enhance_button.pivot_offset = enhance_button.size * 0.5
	enhance_button.scale = Vector2(1.1, 1.1)
	enhance_button.create_tween().tween_property(enhance_button, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
