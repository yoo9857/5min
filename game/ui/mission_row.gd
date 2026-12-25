## 일일 · 기간 미션 한 줄. 진행도와 수령 여부를 따로 보여 주며, 버튼만 입력을 받는다.
extends RefCounted

const SideSkin := preload("res://game/ui/side_skin.gd")
const MONSTER := preload("res://art/sprites/goblin/frame_00.png")
const ICONS := { "attendance": "attendance", "battle": "battle", "win": "ranking", "gold": "coin", "pull": "gacha", "enhance": "weapon" }
const ICON_PX := 62.0
const TITLE_PX := 24
const HONEY := Color("ffdc78")
const MINT := Color("89ebc2")
const ICE := Color("8adbff")


static func create(title: String, action: String, have: int, goal: int, reward: Dictionary, points: int, state: String,
		on_claim: Callable, on_go: Callable) -> PanelContainer:
	var ready_row := state == "ready"
	var done := state == "claimed"
	var row := SideSkin.card("taken" if done else state, 14)
	row.custom_minimum_size.y = 102
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	row.add_child(line)
	var icon := _art(action)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = Color("aac1c5") if done else Color.WHITE
	line.add_child(icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 7 if ready_row or done else 3)
	line.add_child(mid)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	mid.add_child(head)
	var name_label := UiTheme.label(title, TITLE_PX, Color("ffedbd") if ready_row else Color("b3d3d4") if done else Color("f6f7ff"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.add_theme_constant_override("outline_size", 2)
	name_label.resized.connect(fit_title.bind(name_label))
	row.set_meta("title", name_label)
	row.set_meta("icon", icon)
	head.add_child(name_label)
	var shown := clampi(have, 0, goal)
	var count := "%s / %s" % [ShopPage.grouped(shown), ShopPage.grouped(goal)]
	var color := HONEY if ready_row else MINT if done else ICE
	var progress := UiTheme.label(count, 20, color)
	progress.add_theme_constant_override("outline_size", 3)
	head.add_child(progress)
	row.set_meta("count", progress)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 6
	bar.visible = not ready_row and not done
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = maxi(1, goal)
	bar.value = shown
	bar.add_theme_stylebox_override("background", UiTheme.box(Color("0b162e"), Color.TRANSPARENT, 0, 0, 3))
	bar.add_theme_stylebox_override("fill", UiTheme.box(color, color.lightened(0.2), 1, 0, 3))
	mid.add_child(bar)
	var prize := RewardUi.reward_line(reward)
	mid.add_child(prize)
	var reward_text := RewardUi.text(reward)
	if points > 0:
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prize.add_child(spacer)
		var score := UiTheme.label(T.t("daily.points_reward", [points]), 19, HONEY if ready_row else MINT if done else ICE)
		reward_text += " · " + score.text
		score.add_theme_constant_override("outline_size", 2)
		var pill := UiTheme.box(Color("0b142f80"), Color.TRANSPARENT, 0, 1, 8)
		pill.content_margin_left = 10
		pill.content_margin_right = 10
		score.add_theme_stylebox_override("normal", pill)
		prize.add_child(score)
	var text_key := "daily.claim" if ready_row else "daily.go" if state == "doing" else "event.soon_button" if state == "later" else "daily.done"
	var b := SideSkin.secondary(T.t(text_key), 68.0, ready_row, done)
	b.custom_minimum_size.x = 126
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = done or state == "later"
	if not b.disabled:
		b.pressed.connect(on_claim if ready_row else on_go)
	b.accessibility_name = " · ".join([title, count, reward_text, b.text])
	line.add_child(b)
	row.set_meta("button", b)
	row.set_meta("bar", bar)
	row.set_meta("prize", prize)
	row.set_meta("lines", mid)
	return row


## 줄이 몇 개뿐인 창: 줄이 남는 자리를 나눠 갖고, 그만큼 그림과 글도 커진다
static func enlarge(row: Control) -> void:
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(row.get_meta("icon") as Control).custom_minimum_size = Vector2.ONE * 100.0
	(row.get_meta("bar") as Control).custom_minimum_size.y = 10
	var prize: Control = row.get_meta("prize")
	var count: Label = row.get_meta("count")
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prize.add_child(spacer)
	count.reparent(prize, false)
	var name_label: Label = row.get_meta("title")
	name_label.set_meta("px", 31)
	fit_title(name_label)
	(row.get_meta("lines") as Control).add_theme_constant_override("separation", 9)
	for part: Control in prize.get_children():
		if part is Label:
			part.add_theme_font_size_override("font_size", 28)
		else:
			part.custom_minimum_size *= 1.35


static func _art(action: String) -> Control:
	if action != "kills":
		return SideSkin.icon(str(ICONS.get(action, "daily")), ICON_PX)
	var monster := TextureRect.new()
	monster.texture = MONSTER
	monster.custom_minimum_size = Vector2.ONE * ICON_PX
	monster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	monster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	monster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return monster


## 이름이 칸보다 길면 글자를 줄인다 (처음 크기 = meta px)
static func fit_title(label: Label) -> void:
	if label.size.x <= 0:
		return
	var font := label.get_theme_font("font")
	var px := int(label.get_meta("px", TITLE_PX))
	while px > 16 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x:
		px -= 1
	if px != label.get_theme_font_size("font_size"):
		label.add_theme_font_size_override("font_size", px)
