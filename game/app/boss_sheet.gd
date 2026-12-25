## 오른쪽 잿불룡을 누르면 열리는 메아리 골짜기. 준비·편성 중에는 전투를 만들지 않는다.
extends ColorRect

signal edit_requested(tab: String)
signal launch_requested

const RaidRules := preload("res://game/net/raid_rules.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const Portrait := preload("res://game/app/pages/collection_art.gd")
const Board := preload("res://game/app/boss_board.gd")
const BossTrim := preload("res://game/app/boss_trim.gd")

var _entry: Tween
var _frame: SideSkin.Frame
var _spark := BossTrim.Spark.new()
var board: Board
var returning := false
var launch_button: Button
var edit_buttons := {}
var reward: Label
## 이길 때마다 받는 발톱 · 비늘 · 보석 (오늘 남은 번수가 있을 때)
var loot: RaidLoot
var purse: DragonPurse
var best: Label
var details: Label
var _items := {}
var _avatar: TextureRect
var _weapon: TextureRect
var _coin: Control
var _replay: Label
var _steps: Array[Button] = []


func _ready() -> void:
	var box := SideSkin.mount(self, "boss", T.t("boss.map"), true, BossTrim.EMBER)
	color = Color("100613d9")
	_frame = get_meta("side_frame")
	_spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_spark)
	_frame.caption.add_theme_color_override("font_outline_color", Color("270d12"))
	_frame.caption.add_theme_color_override("font_color", Color("fff1c2"))
	box.add_theme_constant_override("separation",8)
	var space: Control = box.get_meta("space")
	var body := SideSkin.scroll(box, 1050)
	body.add_theme_constant_override("separation",8)
	var map := SideSkin.card("navy", 10)
	body.add_child(map)
	var guide := VBoxContainer.new()
	guide.add_theme_constant_override("separation",5)
	map.add_child(guide)
	board = Board.new()
	guide.add_child(board)
	guide.add_child(_controls())
	board.phase_changed.connect(_highlight)
	space.resized.connect(_fit_board.bind(space))
	_fit_board(space)
	_replay = UiTheme.label(T.t("boss.ready.replay"), 20, ShopSkin.IVORY)
	_replay.clip_text = true
	ShopSkin.fit(_replay,20)
	body.add_child(_replay)
	body.add_child(_records())
	body.add_child(_loadout())
	box.add_child(UiTheme.label(T.t("boss.ready.rule"), 21, ShopSkin.GOLD))
	launch_button = UiTheme.button(T.t("boss.ready.launch"), 90)
	UiTheme.primary(launch_button)
	for state: String in ["normal","hover","pressed"]:
		var tint := Color("ffcb87") if state=="normal" else Color.WHITE if state=="hover" else Color("e79a68")
		launch_button.add_theme_stylebox_override(state,UiTheme.battle_skin("btn_primary",launch_button.get_theme_stylebox(state),tint))
		var key := "font_color" if state=="normal" else "font_"+state+"_color"
		launch_button.add_theme_color_override(key,Color("3b150a"))
	launch_button.focus_mode = Control.FOCUS_NONE
	launch_button.clip_text = true
	launch_button.add_theme_stylebox_override("disabled", UiTheme.skin_or("tab_cell", UiTheme.box(ShopSkin.INK, ShopSkin.LINE, 2)))
	launch_button.add_theme_color_override("font_disabled_color", ShopSkin.IVORY)
	launch_button.pressed.connect(_launch)
	box.add_child(launch_button)
	Backend.busy_changed.connect(_on_busy)


## 짧은 폰에서는 지도 높이를 먼저 줄인다. 스크롤은 위쪽 내용에만 적용한다.
func _fit_board(space: Control) -> void:
	board.custom_minimum_size.y = clampf(space.size.y - 691.0, 252.0, 490.0)


func _controls() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",6)
	for id: String in ["boss.ready.step","boss.ready.evade","boss.ready.hit"]:
		var i := _steps.size()
		var button := Button.new()
		button.text = T.t(id)
		button.set_meta("no_click_fx",true)
		button.add_theme_constant_override("outline_size",0)
		button.custom_minimum_size.y = 56
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",21)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.toggle_mode = true
		button.add_theme_stylebox_override("normal",_tab_skin(Color("292130"),Color("926949")))
		button.add_theme_stylebox_override("hover",_tab_skin(Color("49313b"),Color("f3c887")))
		var tint: Color = Board.TONES[i]
		for state: String in ["pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state,_tab_skin(Color("192940").lerp(tint,0.18),tint))
			button.add_theme_color_override("font_"+state+"_color",tint)
		button.add_theme_color_override("font_color",ShopSkin.MUTED)
		button.add_theme_color_override("font_focus_color",ShopSkin.IVORY)
		button.draw.connect(_step_number.bind(button,i))
		button.pressed.connect(board.play_from.bind(i))
		_steps.append(button)
		bar.add_child(button)
	return bar


func _tab_skin(fill: Color,edge: Color) -> StyleBoxFlat:
	var skin := UiTheme.box(fill,edge,2,3,9)
	skin.content_margin_left = 36
	return skin


func _step_number(button: Button,index: int) -> void:
	var pos := Vector2(28,button.size.y*0.5)
	var tint: Color = Board.TONES[index] if button.button_pressed else ShopSkin.MUTED
	button.draw_circle(pos,16,ShopSkin.INK,true,-1,true)
	button.draw_arc(pos,15,0,TAU,32,tint,1.6,true)
	var font := button.get_theme_font("font")
	var baseline := roundf((font.get_ascent(19)-font.get_descent(19))*0.5)
	button.draw_string(font,pos+Vector2(-15,baseline),str(index+1),HORIZONTAL_ALIGNMENT_CENTER,30,19,tint)


func _highlight(index: int) -> void:
	for i: int in _steps.size():
		_steps[i].set_pressed_no_signal(index==i)
	_replay.text = T.t("boss.ready.double" if index==2 else "boss.ready.replay")


func _loadout() -> PanelContainer:
	var frame := SideSkin.card("navy", 12)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	frame.add_child(line)
	for id: String in ["character","weapon","tower"]:
		var button := Button.new()
		button.custom_minimum_size.y = 118
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.accessibility_name = T.t("nav."+id)
		button.add_theme_stylebox_override("normal",UiTheme.box(Color("25202e"),Color("a57c5d"),1,0,11))
		button.add_theme_stylebox_override("hover",UiTheme.box(Color("543334"),ShopSkin.GOLD,2,0,11))
		button.add_theme_stylebox_override("pressed",UiTheme.box(Color("301621"),ShopSkin.GOLD,2,0,11))
		line.add_child(button)
		var art: Control
		if id=="tower":
			art = SideSkin.icon(id,50)
		else:
			var picture := TextureRect.new()
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art = picture
			if id=="character":
				_avatar = picture
			else:
				_weapon = picture
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if id=="character":
			var mask := ShopSkin.panel(Color.WHITE,Color.TRANSPARENT,14,0)
			mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
			ShopSkin.place(button,mask,10,9,72,71,Rect2())
			ShopSkin.place(mask,art,0,0,0,0)
		else:
			ShopSkin.place(button,art,10,9,72,71,Rect2())
		var caption := ShopSkin.text(button.accessibility_name,20,ShopSkin.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		ShopSkin.place(button,caption,74,10,-16,67,Rect2(0,0,1,0))
		ShopSkin.fit(caption,20)
		var arrow := UiTheme.label("›",28,ShopSkin.GOLD)
		ShopSkin.place(button,arrow,-20,10,-4,67,Rect2(1,0,0,0))
		var label := ShopSkin.text("",21,ShopSkin.IVORY,HORIZONTAL_ALIGNMENT_CENTER)
		ShopSkin.place(button,label,4,73,-4,-5)
		label.resized.connect(_fit_item.bind(label))
		_items[id] = label
		button.pressed.connect(_edit.bind(id))
		edit_buttons[id] = button
	return frame


func _fit_item(label: Label) -> void:
	if label.size.x < 1.0:
		return
	var font := label.get_theme_font("font")
	var px := 21
	while px > 14 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x - 4:
		px -= 1
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size", px)


func _records() -> PanelContainer:
	var card := SideSkin.card("gold", 12)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	card.add_child(stack)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	stack.add_child(row)
	row.add_child(UiTheme.label(T.t("boss.ready.reward"), 21, ShopSkin.GOLD))
	_coin = SideSkin.icon("coin", 35)
	row.add_child(_coin)
	reward = UiTheme.label("", 28, ShopSkin.IVORY)
	row.add_child(reward)
	loot = RaidLoot.new()
	row.add_child(loot)
	purse = DragonPurse.new(DragonPurse.Look.FLAT)
	purse.disabled = true
	purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse.position = Vector2(8, 8)
	board.add_child(purse)
	var second := HBoxContainer.new()
	second.alignment = BoxContainer.ALIGNMENT_CENTER
	second.add_theme_constant_override("separation", 10)
	stack.add_child(second)
	second.add_child(UiTheme.label(T.t("boss.ready.best"), 21, ShopSkin.GOLD))
	best = UiTheme.label("", 26, ShopSkin.IVORY)
	second.add_child(best)
	details = ShopSkin.text("", 20, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(details)
	ShopSkin.fit(details,20)
	return card


func open() -> void:
	var entrance := not returning
	var intro := entrance and Profile.raid_best_ms() == 0
	returning = false
	show()
	board.prepare(intro)
	refresh()
	if _entry != null:
		_entry.kill()
	_spark.progress = 1.0
	board.modulate = Color.WHITE
	var badge: Control = get_meta("side_badge")
	badge.pivot_offset = badge.size * 0.5
	badge.scale = Vector2.ONE
	if entrance:
		board.modulate = Color("82352c45")
		_entry = create_tween().set_parallel()
		_entry.tween_property(_spark,"progress",1.0,0.74).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_entry.tween_property(badge,"scale",Vector2.ONE,0.34).from(Vector2.ONE*1.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_entry.tween_property(board,"modulate",Color.WHITE,0.24).set_delay(0.065).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _edit(id: String) -> void:
	returning = true
	hide()
	edit_requested.emit(id)


func _on_busy(_on: bool) -> void:
	if visible:
		refresh()


func _launch() -> void:
	refresh()
	if not visible or launch_button.disabled:
		return
	if Backend.raid_pending():
		Backend.sync()
	else:
		launch_requested.emit()


func refresh() -> void:
	var hero := Profile.selected_class()
	var weapon := Profile.worn_weapon(hero) if hero != "" else ""
	_avatar.texture = Portrait.avatar(hero) if hero != "" else null
	board.avatar = _avatar.texture
	board.queue_redraw()
	_weapon.texture = WeaponPage.art(weapon) if weapon != "" else null
	_items.character.text = Gacha.item_name("character", hero)
	_items.weapon.text = Gacha.item_name("weapon", weapon)
	_items.tower.text = T.t("boss.ready.deck", [GameDB.basic_deck().size(), Profile.hero_deck().size()])
	for key: String in _items:
		var label: Label = _items[key]
		_fit_item(label)
		edit_buttons[key].accessibility_description = label.text
	var pending := Backend.raid_pending()
	var retry := pending and not Backend.busy()
	var amount := Profile.raid_reward()
	var ms := Profile.raid_best_ms()
	best.text = "—" if pending or ms <= 0 else EndlessPlan.clock(ms / 1000.0) + ".%03d" % (ms % 1000)
	var left := RaidRules.clears_left(Profile.data["raid"], RaidRules.today(), GameDB.bal("boss", {}))
	loot.tell(GameDB.bal("boss.clear_reward", {}) if left > 0 and not pending else {})
	reward.text = "—" if pending else str(amount)
	reward.visible = pending or amount > 0 or left <= 0
	_coin.visible = not pending and reward.visible
	reward.add_theme_color_override("font_color",ShopSkin.GOLD)
	var first := int(GameDB.bal("boss.first_coins", 0))
	var daily := int(GameDB.bal("boss.daily_coins", 0))
	if pending:
		details.text = T.t("boss.result.unconfirmed" if retry else "boss.ready.wait")
	elif amount <= 0:
		details.text = T.t("boss.ready.claimed")
	elif amount == daily:
		details.text = T.t("boss.ready.daily", [daily])
	else:
		details.text = T.t("boss.ready.first", [first, maxi(0, amount - first)])
	if not pending and left > 0:
		details.text = (details.text + "  ·  " if amount > 0 else "") + T.t("boss.ready.left", [left, int(GameDB.bal("boss.clears_per_day", 0))])
	_replay.visible = board.layout != null
	var reason := ""
	if board.layout == null:
		reason = T.t("boss.error.map")
	elif not SideSkin.ShortcutArt.boss_unlocked():
		reason = SideSkin.ShortcutArt.boss_lock()
	elif hero == "" or not Profile.has("character", hero):
		reason = T.t("boss.error.entry")
	elif pending and not retry:
		reason = T.t("boss.ready.wait")
	launch_button.disabled = reason != ""
	launch_button.text = reason if launch_button.disabled else T.t("side.reload" if retry else "boss.ready.launch")
	launch_button.add_theme_font_size_override("font_size", 24 if launch_button.disabled else 35)
