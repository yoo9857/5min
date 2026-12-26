## 가이드북의 종이 위에 쓰는 것들: 글 · 칸 · 그림 · 가기 단추 · 재료 표. 가로의 펼친 책과 세로의 양피지가 같은 잉크를 쓴다 (docs/DESIGN.md 「가로 화면」의 책 규칙)
extends RefCounted

const Album := preload("res://game/app/pages/collection_album.gd")
const Print := preload("res://game/app/pages/tower_print.gd")
const INK := Color("4a2c17")
const FAINT := Color("8b6238")
const RED := Color("a3271c")
const GREEN := Color("1d6b45")
const NAVY := Color("27406b")
const BRIGHT := Color("ffe9b8")
## 아직 못 펴는 것의 그림: 색이 빠지고 잉크만 남는다
const GHOST := Color(0.46, 0.33, 0.22, 0.5)
const FrostRoster := preload("res://game/entities/frost_roster.gd")
const SideLink := preload("res://game/app/pages/story_shortcut.gd")
const COIN := "res://art/ui/icons/coin.png"
const GEM := "res://art/ui/icons/gem.png"
const CLAW := "res://art/ui/icons/claw.png"
const SCALE := "res://art/ui/icons/scale.png"
const FOE := "res://art/sprites/%s/frame_00.png"


## 여러 줄 글. 한국어는 낱말 가운데에서 꺾이지 않는다
static func text(words: String, px: int, tone := INK, side := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Print.ink(Guide.keep(words), px, tone, side)
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## 한 줄 글 (칸에 맞춰 글자를 줄이지 않는다)
static func line(words: String, px: int, tone := INK) -> Label:
	var label := Print.ink(words, px, tone)
	label.clip_text = false
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


static func picture(tex: Texture2D, px: float, tall := 0.0) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size = Vector2(px, tall if tall > 0.0 else px)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pic


## 그림 하나를 이름으로. "boss" = 잿불룡의 얼굴
static func emblem(path: String) -> Texture2D:
	return SideLink.ART[path] if SideLink.ART.has(path) else load(path) as Texture2D


static func art(path: String, px: float, tall := 0.0) -> TextureRect:
	return picture(load(path) as Texture2D if ResourceLoader.exists(path) else null, px, tall)


static func row(gap: int, parent: Control = null) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(box)
	return box


static func column(gap: int, parent: Control = null) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(box)
	return box


## 잉크 선으로 두른 칸. tone = 옅게 깔리는 물감
static func plate(pad: Vector2, tone := FAINT, wash := 0.08) -> PanelContainer:
	var card := PanelContainer.new()
	var skin := UiTheme.box(Color(tone, wash), Color(tone, 0.42), 1, 0, 9)
	skin.content_margin_left = pad.x
	skin.content_margin_right = pad.x
	skin.content_margin_top = pad.y
	skin.content_margin_bottom = pad.y
	card.add_theme_stylebox_override("panel", skin)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


## 작은 제목과 가는 줄
static func head(words: String, px := 23) -> HBoxContainer:
	var box := row(10)
	box.add_child(line(words, px, RED))
	var rule := Control.new()
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.draw.connect(func() -> void:
		var y := rule.size.y * 0.55
		rule.draw_polyline_colors(PackedVector2Array([Vector2(0, y), Vector2(rule.size.x, y)]), PackedColorArray([Color(FAINT, 0.7), Color(FAINT, 0.05)]), 1.5, true))
	box.add_child(rule)
	return box


## 남색 물감 단추. 그 일을 하는 화면으로 데려간다
static func go(words: String, act: Callable, height := 54.0, px := 22) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(words.length() * px * (0.60 if Profile.language() == "en" else 0.92) + height * 1.7, height)
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = words
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		Album.bar(b, Album.NAVY, Rect2(Vector2.ZERO, b.size), b.button_pressed, b.is_hovered())
		Print.say(b, words, Rect2(Vector2(height * 0.55, 0), b.size - Vector2(height * 1.1, 0)), px, BRIGHT))
	ClickFx.sounds(b, "page_pick")
	b.pressed.connect(act)
	return b


## 줄 전체가 눌리는 칸: 그림 · 이름 · 한 줄 설명 · 오른쪽 끝의 상태나 꺾쇠. act 가 비었으면 눌리지 않는다
static func way(icon: Texture2D, title: String, note: String, act: Callable, state := "", good := true, px := 21, tall := 0.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not act.is_valid()
	b.accessibility_name = title
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.set_meta(ClickFx.KEEP_SCALE, true)
	for key: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		var lift := b.is_hovered() and not b.disabled
		b.draw_style_box(UiTheme.box(Color(NAVY if lift else FAINT, 0.13 if lift else 0.07), Color(NAVY if lift else FAINT, 0.7 if lift else 0.35), 1, 0, 9), Rect2(Vector2.ZERO, b.size))
		if state == "" and not b.disabled:
			var at := Vector2(b.size.x - 20.0, b.size.y * 0.5)
			b.draw_polyline(PackedVector2Array([at + Vector2(-5, -9), at + Vector2(4, 0), at + Vector2(-5, 9)]), NAVY, 3.0, true))
	var inside := row(10, b)
	ShopSkin.pin(inside, 9, 5, -32 if state == "" else -10, -5)
	inside.add_child(picture(icon, maxf(px * 2.1, tall * 0.62)))
	var words := column(0, inside)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_of := line(title, px)
	name_of.clip_text = true
	words.add_child(name_of)
	ShopSkin.fit(name_of, px, 14)
	if note != "":
		var small := text(note, px - 5, FAINT)
		small.max_lines_visible = 2
		small.add_theme_constant_override("line_spacing", -2)
		words.add_child(small)
	if state != "":
		inside.add_child(line(state, px - 2, GREEN if good else RED))
	b.custom_minimum_size.y = maxf(tall, px * 2.1 + 16.0)
	ClickFx.sounds(b, "page_pick")
	if act.is_valid():
		b.pressed.connect(act)
	return b


## 고르는 탭 줄. pick(차례) 를 부른다. 돌려주는 줄의 메타 tabs = 단추들
static func tabs(names: Array[String], px: int, tall: float, pick: Callable) -> HBoxContainer:
	var bar := row(6)
	var list: Array[Button] = []
	for i: int in names.size():
		var b := Print.tab(names[i], px, "page_pick")
		b.custom_minimum_size.y = tall
		b.pressed.connect(func() -> void: pick.call(i))
		bar.add_child(b)
		list.append(b)
	bar.set_meta("tabs", list)
	return bar


static func choose(bar: HBoxContainer, at: int) -> void:
	var list: Array[Button] = bar.get_meta("tabs")
	for i: int in list.size():
		Print.press(list[i], i == at)


## 드는 재료 하나: 그림 · 필요한 수 · 가진 수 (모자라면 붉게)
static func cost(tex: Texture2D, need: int, have: int, px := 24) -> HBoxContainer:
	var box := row(8)
	box.add_child(picture(tex, px * 2.0))
	var words := column(0, box)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(line(grouped(need), px, INK if have >= need else RED))
	words.add_child(line(T.t("guidebook.have", [grouped(have)]), px - 8, GREEN if have >= need else RED))
	var gauge := Control.new()
	gauge.custom_minimum_size = Vector2(px * 3.6, 12)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.draw.connect(func() -> void:
		var bar := Rect2(0, 4, gauge.size.x, 7)
		var full := clampf(float(have) / maxf(1.0, need), 0.0, 1.0)
		gauge.draw_style_box(UiTheme.box(Color(FAINT, 0.25), Color.TRANSPARENT, 0, 0, 4), bar)
		if full > 0.0:
			gauge.draw_style_box(UiTheme.box(GREEN if full >= 1.0 else RED, Color.TRANSPARENT, 0, 0, 4), Rect2(bar.position, Vector2(maxf(7.0, bar.size.x * full), bar.size.y))))
	words.add_child(gauge)
	return box


static func grouped(value: int) -> String:
	var digits := str(value)
	var out := ""
	for i: int in digits.length():
		out += digits[i]
		var left := digits.length() - 1 - i
		if left > 0 and left % 3 == 0:
			out += ","
	return out


## 알릴 것이 있다: 붉은 점
static func dot(c: CanvasItem, at: Vector2, r := 7.0) -> void:
	c.draw_circle(at, r, BRIGHT, true, -1.0, true)
	c.draw_circle(at, r - 1.6, Color("ed3759"), true, -1.0, true)


## 새로 열린 장의 붉은 표. at = 표의 가운데
static func fresh(c: Control, at: Vector2, wide := true) -> void:
	var box := Rect2(Vector2.ZERO, Vector2(50, 25) if wide else Vector2(42, 21))
	box.position = at - box.size * 0.5
	c.draw_style_box(UiTheme.box(RED, Color(BRIGHT, 0.9), 1, 0, 6), box)
	Print.say(c, T.t("guidebook.new"), box.grow_individual(-3, 0, -3, 0), 15 if wide else 13, BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, 8)


static func space(tall: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = tall
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## 마물의 그림. stage = 그 마물이 나오는 판
static func foe_picture(stage: String, role: String) -> Texture2D:
	var path := FOE % FrostRoster.sprite(stage, role)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
