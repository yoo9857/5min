## 아직 열리지 않은 장: 색이 빠진 그림에 푸른 봉인 하나, 그 아래에 여는 두 갈래 (스테이지 깨기 · 그 일을 처음 해 보기). 갈래를 누르면 그 일을 하는 화면으로 간다.
## 조건을 채운 뒤 처음 펴면 봉인이 깨지고 그림에 물감이 번진 다음 진짜 장이 놓인다 (unseal)
extends "res://game/app/guide/book/guide_leaf.gd"

const CLASP := preload("res://art/ui/guide/clasp.png")
const WAKE := preload("res://game/app/guide/book/emblem_wake.gdshader")
const BLOT := preload("res://game/ui/draft_blot.gdshader")
const SPARK := preload("res://art/gacha/spark_star.png")
const FLAG := "res://art/story/flag_clear.png"
## 처음 해 볼 일 → [그림, 그 일을 하는 화면]. 여기 없는 일(용의 재료)은 말없이 연다
const DEEDS := {
	"supply": ["res://art/ui/supply/all_rate.png", "battle"], "weakness": ["res://art/ui/icons/battle.png", "battle"],
	"enhance": ["res://art/ui/icons/character.png", "character"], "summon": ["res://art/ui/icons/gacha.png", "pull:character"],
	"weapon": ["res://art/ui/icons/weapon.png", "pull:weapon"], "part": ["res://art/ui/icons/tower.png", "pull:part"],
}
const PICTURE := 226.0
const SEAL := 118.0
## 글과 여는 방법이 차지하는 높이 (남는 자리는 그림이 쓴다)
const BELOW := 252.0
## 봉인이 깨지는 때 · 물감이 번지는 동안 · 다 번진 그림을 보고 있는 동안
const CRACK_SEC := 0.42
const SOAK_SEC := 0.85
const REST_SEC := 0.4

var chapter := ""
var ways: Array[Button] = []
var _picture := TextureRect.new()
var _seal := TextureRect.new()
var _words: Label
var _paths: VBoxContainer
var _sparks := Control.new()
var _burst := -1.0


func _build() -> void:
	ways.clear()
	var stage := Control.new()
	stage.custom_minimum_size.y = clampf(room.y - BELOW, PICTURE + 30.0, PICTURE + 130.0)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var wash := ColorRect.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blot := ShaderMaterial.new()
	blot.shader = BLOT
	blot.set_shader_parameter("tone", Color("c9a068"))
	blot.set_shader_parameter("wet", 1.0)
	blot.set_shader_parameter("power", 0.5)
	blot.set_shader_parameter("seed", float(hash(chapter) % 17))
	blot.set_shader_parameter("fibre", Kit.Album.FIBRE)
	wash.material = blot
	ShopSkin.place(stage, wash, -360, -190, 360, 190, Rect2(0.5, 0.5, 0, 0))
	_picture = Kit.picture(GuideBook.picture_of(chapter), PICTURE)
	var paint := ShaderMaterial.new()
	paint.shader = WAKE
	paint.set_shader_parameter("fibre", Kit.Album.FIBRE)
	_picture.material = paint
	ShopSkin.place(stage, _picture, -PICTURE * 0.5, -PICTURE * 0.5, PICTURE * 0.5, PICTURE * 0.5, Rect2(0.5, 0.5, 0, 0))
	_seal = Kit.picture(CLASP, SEAL)
	_seal.pivot_offset = Vector2.ONE * SEAL * 0.5
	ShopSkin.place(stage, _seal, 28, 14, 28 + SEAL, 14 + SEAL, Rect2(0.5, 0.5, 0, 0))
	_sparks = Control.new()
	_sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sparks.draw.connect(_draw_sparks)
	ShopSkin.place(stage, _sparks, 0, 0, 0, 0)
	_words = Kit.text(T.t("guidebook.sealed"), 27, Kit.RED, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_words)
	_paths = Kit.column(10, self)
	_paths.add_child(Kit.space(6))
	_paths.add_child(Kit.head(T.t("guidebook.sealed.how"), 23))
	_choices(Guide.chapter_rule(chapter))


## 여는 갈래: 스테이지 · 처음 해 볼 일
func _choices(rule: Dictionary) -> void:
	var line := BoxContainer.new()
	line.vertical = not wide
	line.add_theme_constant_override("separation", 14 if wide else 8)
	_paths.add_child(line)
	var code := GameDB.stage_code(str(rule.get("stage", "")))
	_way(line, FLAG, T.t("guidebook.sealed.stage", [code]), T.t("guidebook.sealed.stage_note"), "battle")
	var deed := str(rule.get("deed", ""))
	if DEEDS.has(deed):
		var either := Kit.line(T.t("guidebook.sealed.or"), 20, Kit.FAINT)
		either.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		either.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.add_child(either)
		_way(line, str(DEEDS[deed][0]), T.t("guidebook.deed.%s" % deed), T.t("guidebook.sealed.deed_note"), str(DEEDS[deed][1]))
	elif wide:
		line.custom_minimum_size.x = room.x * 0.52
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _way(line: BoxContainer, icon: String, title: String, note: String, where: String) -> void:
	var b := Kit.way(load(icon) as Texture2D, title, note, func() -> void: left.emit(where), "", true, 23, 84.0)
	line.add_child(b)
	ways.append(b)


## 봉인이 떨리다 깨지고, 물감이 번지고, 다 번지면 done
func unseal(done: Callable) -> void:
	_paths.hide()
	_words.text = T.t("guidebook.opened")
	_words.modulate.a = 0.0
	var paint := _picture.material as ShaderMaterial
	var show_up := create_tween()
	show_up.tween_method(func(t: float) -> void: _seal.rotation = sin(t * 34.0) * 0.07 * t * Calm.shake(), 0.0, 1.0, CRACK_SEC)
	show_up.tween_callback(func() -> void:
		Sfx.play("gacha_crack")
		Sfx.play("ink_bloom")
		_burst = 0.0)
	show_up.tween_property(_seal, "scale", Vector2.ONE * 1.5, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	show_up.parallel().tween_property(_seal, "modulate:a", 0.0, 0.2)
	show_up.parallel().tween_property(_words, "modulate:a", 1.0, 0.3)
	show_up.parallel().tween_method(func(t: float) -> void: paint.set_shader_parameter("wake", t), 0.0, 1.0, SOAK_SEC)
	show_up.parallel().tween_method(_fly, 0.0, 1.0, SOAK_SEC)
	show_up.tween_interval(REST_SEC)
	show_up.tween_callback(done)


func _fly(t: float) -> void:
	_burst = t
	_sparks.queue_redraw()


## 봉인이 깨진 자리에서 흩어지는 금가루
func _draw_sparks() -> void:
	if _burst <= 0.0 or _burst >= 1.0:
		return
	var from := _sparks.size * 0.5 + Vector2(28, 14) + Vector2.ONE * SEAL * 0.5
	for i: int in 14:
		var turn := TAU * i / 14.0 + 0.37 * (i % 3)
		var speed := 74.0 + 46.0 * ((i * 7) % 5) / 4.0
		var fall := 60.0 * _burst * _burst
		var at := from + Vector2.from_angle(turn) * speed * (1.0 - pow(1.0 - _burst, 2.4)) + Vector2(0, fall)
		var side := (17.0 + 9.0 * (i % 3)) * (1.0 - _burst)
		_sparks.draw_texture_rect(SPARK, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(0.86, 0.55, 0.12, 0.95 * (1.0 - _burst)))
