## 지도 옆 바로 가기. 숫자는 지금 누를 수 있는 보상 수다. 잠금과 수령 완료는 별도 표식으로 구분한다.
extends Button

enum Shape { MAP, RAIL, BANNER }
const Look := preload("res://game/app/pages/shortcut_look.gd")
const FACES := preload("res://art/raid/seal.png")
const RING := preload("res://art/ui/kit_battle/ring.png")
static var ART := {
	"attendance": preload("res://art/ui/shortcuts/attendance.png"),
	"invite": preload("res://art/ui/shortcuts/invite.png"),
	"event": preload("res://art/ui/shortcuts/event.png"),
	"ranking": preload("res://art/ui/shortcuts/ranking.png"),
	"daily": preload("res://art/ui/shortcuts/daily.png"),
	"endless": preload("res://art/ui/shortcuts/endless.png"),
	"boss": dragon_face(0),
	"mail": preload("res://art/ui/shortcuts/mail.png"),
}
const SHADE := preload("res://art/gacha/spark_dot.png")
const INK := Color("100e20")
const LIGHT := Color("ffefaf")
const PLATE := preload("res://art/ui/kit/chip.png")
const LIT := preload("res://art/ui/kit/chip_active.png")
const SEAL := preload("res://art/story/seal_clear.png")
const BEZEL := preload("res://art/skills/special/frame.png")
const FLARE := preload("res://art/gacha/spark_star.png")
const WIDTH := 92.0
const MAX_HEIGHT := 118.0


var has_reward: bool:
	get:
		return _count > 0
## 세로 = 지도 옆 단추, 가로 = 오른쪽 막대 칸 · 도전 배너 (배치가 정한다). unit = 페이지를 키운 배율, notes · view = 배너의 둘째 줄 후보(긴 것부터)와 풍경
var shape := Shape.MAP
var unit := 1.0
var notes: Array[String] = []
var view: Texture2D
var _id := ""
var _count := 0
var _status := ""
var _art: Texture2D
var _wide := false
var _boss := false
var _seen_unlock := false
var _tilt := 0.0
var _glint := 1.0
var _bounce: Tween
var _lift := 0.0:
	set(value):
		_lift = value
		queue_redraw()


func _init(id: String) -> void:
	_id = id
	_art = ART[id]
	_boss = id == "boss"
	_wide = id in ["invite", "endless", "mail"]
	tooltip_text = T.t("side." + id)
	accessibility_name = tooltip_text
	focus_mode = Control.FOCUS_NONE
	set_meta("no_click_fx", true)
	button_down.connect(_press)
	button_up.connect(_release)
	if _boss:
		visibility_changed.connect(_awaken)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)


static func boss_unlocked() -> bool:
	if not bool(GameDB.bal("boss.enabled", false)):
		return false
	return (Profile.dev_mode() and not Backend.is_online()) or Profile.stage_stars(str(GameDB.bal("boss.unlock_stage", ""))) > 0


static func boss_lock() -> String:
	if not bool(GameDB.bal("boss.enabled", false)):
		return T.t("boss.closed")
	var id := str(GameDB.bal("boss.unlock_stage", ""))
	return T.t("boss.locked", [GameDB.stage_code(id), T.data("stage", id, "name", "")])


func _awaken() -> void:
	if _seen_unlock or not is_visible_in_tree() or not boss_unlocked():
		return
	_seen_unlock = true
	var swing := create_tween().set_trans(Tween.TRANS_SINE)
	swing.tween_method(_angle, 0.0, -0.12, 0.18)
	swing.tween_method(_angle, -0.12, 0.06, 0.26)
	swing.tween_method(_angle, 0.06, 0.0, 0.18)


func _angle(value: float) -> void:
	_tilt = value
	queue_redraw()


func update_badge(count: int, status := "") -> void:
	if _boss and status == "":
		_awaken()
	if _count == count and _status == status:
		return
	_count = count
	_status = status
	accessibility_description = ""
	if status == "locked":
		accessibility_description = boss_lock() if _boss else T.t("endless.locked", [GameDB.stage_code(str(GameDB.bal("endless.unlock_stage", "")))])
	elif status == "done":
		accessibility_description = T.t("daily.done")
	elif count > 0:
		accessibility_description = T.t("side.ready", [count])
	queue_redraw()


func _press() -> void:
	if _bounce != null:
		_bounce.kill()
	_lift = -1.0
	if _boss:
		create_tween().tween_method(func(t: float) -> void:
			_glint = t
			queue_redraw(), 0.0, 1.0, 0.22)


func _release() -> void:
	if _bounce != null:
		_bounce.kill()
	_bounce = create_tween()
	_bounce.tween_property(self, "_lift", 0.0, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if size.y < 40:
		return
	var down := get_draw_mode() == BaseButton.DRAW_PRESSED
	var active := down or get_draw_mode() == BaseButton.DRAW_HOVER
	if shape == Shape.RAIL:
		Look.cell(self, _art, _wide, _count, _status, active, down, unit)
		return
	if shape == Shape.BANNER:
		_emblem(Look.banner(self, _id, view, notes, _status == "locked", active, down), active, down)
		return
	var lift := -1.0 if down else _lift
	var compact := size.y < 92
	var marked := has_reward or not _status.is_empty()
	var label_h := clampf(roundf(size.y * 0.30), 25, 32)
	var mid := size.x * 0.5
	var edge := minf(size.y - label_h - 4, 77)
	var top := roundf((size.y - label_h - edge) * 0.5)
	var center := Vector2(mid - (5 if compact and marked else 0), top + edge * 0.53 - lift * 3)
	var extent := minf(edge * (1.19 if _wide else 1.02), WIDTH - 3) * (1.0 + lift * 0.11)
	var glow := Vector2(size.x + 81, edge + 67)
	draw_texture_rect(SHADE, Rect2(center - glow * 0.5, glow), false, Color("06091afb"))
	var shade := Rect2(center - Vector2.ONE * extent * 0.5, Vector2.ONE * extent)
	var glint := Color("ffb930bd") if active or has_reward else Color("5378ff5a")
	draw_texture_rect(SHADE, shade.grow(19), false, glint)
	var tint := Color("b2a9c5") if _status == "locked" else Color.WHITE
	if _boss:
		_dragon(center, extent, active, down)
	else:
		for offset: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(0, 3)]:
			draw_texture_rect(_art, Rect2(shade.position + offset, shade.size).grow(1), false, Color("0a0716da"))
		draw_texture_rect(_art, shade, false, UiTheme.HOVER_TINT if active else tint)
	if has_reward or active:
		var sparkle := center - Vector2(extent * 0.39, extent * 0.23)
		draw_texture_rect(FLARE, Rect2(sparkle - Vector2.ONE * 12, Vector2.ONE * 24), false, LIGHT)
	var plaque := Rect2(-3, top + edge - 2 - lift * 2, size.x + 6, label_h)
	_name_plate(plaque, active)
	if _glint < 1.0:
		var x := lerpf(7, size.x - 7, _glint)
		draw_texture_rect(SHADE, Rect2(x - 19, plaque.position.y, 38, plaque.size.y), false, Color(Color.WHITE, sin(_glint * PI)))
	if marked:
		_mark(Vector2(size.x - 12, top + 17 - lift * 2), compact)


func _emblem(box: Rect2, active: bool, down: bool) -> void:
	var at := box.get_center()
	if _boss:
		_dragon(at, box.size.y * 0.98, active, down)
		return
	var span := Vector2.ONE * box.size.y * (1.04 if _wide else 0.9)
	draw_texture_rect(_art, Rect2(at - span * 0.5 + Vector2(0, 3), span), false, Color("0a0716c0"))
	draw_texture_rect(_art, Rect2(at - span * 0.5, span), false, Color("a7a3bd") if _status == "locked" else Color.WHITE)


static func dragon_face(index: int) -> AtlasTexture:
	var cell := FACES.get_width()/5.0
	var face := AtlasTexture.new()
	face.atlas = FACES
	face.region = Rect2(cell*index,0,cell,FACES.get_height())
	face.filter_clip = true
	return face


func _dragon(at: Vector2, span: float, active: bool, down: bool) -> void:
	var locked := _status=="locked"
	var face := 3 if down else (2 if active or absf(_tilt)>0.055 else 0)
	draw_set_transform(at, _tilt, Vector2.ONE*span/78.0)
	draw_texture_rect(SHADE,Rect2(-64,-64,128,128),false,Color("ff431de6") if not locked else Color("271328"))
	draw_circle(Vector2(0,2),40,INK,true,-1,true)
	draw_texture_rect(RING,Rect2(-39,-39,78,78),false)
	draw_circle(Vector2.ZERO,31,Color("4b0c1c"),true,-1,true)
	var cell := FACES.get_width()/5.0
	var tint := Color("cca9ad") if locked else Color(1.28,1.16,1.12)
	draw_texture_rect_region(FACES,Rect2(-36,-36,72,72),Rect2(cell*face,0,cell,FACES.get_height()),tint)
	if not locked:
		for x: int in [-10,10]:
			draw_texture_rect(SHADE,Rect2(x-7,-8,14,14),false,Color("ffac15"))
		if down:
			draw_texture_rect(FLARE,Rect2(-16,0,32,32),false,LIGHT)
	draw_set_transform(Vector2.ZERO)


func _name_plate(r: Rect2, active: bool) -> void:
	draw_texture_rect(PLATE, Rect2(r.position + Vector2(0, 2), r.size), false, Color("0a0716e6"))
	draw_texture_rect(LIT if active else PLATE, r, false)
	var font := get_theme_font("font")
	var px := 18
	while px > 12 and font.get_string_size(tooltip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 16:
		px -= 1
	var baseline := r.get_center().y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	var origin := Vector2(0, roundf(baseline))
	if not active:
		draw_string_outline(font, origin, tooltip_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 3, INK)
	draw_string(font, origin, tooltip_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, Color("482004") if active else Color("fff7df"))


func _mark(at: Vector2, compact: bool) -> void:
	if _status == "done":
		var span := 36.0 if compact else 42.0
		draw_texture_rect(SEAL, Rect2(at - Vector2(0.5, 0.42) * span, Vector2.ONE * span), false)
		return
	var locked := _status == "locked"
	var radius := 15.0 if compact else 17.0
	if _count >= 10:
		radius += 3
	at += Vector2(-1, 1) * (radius - 15)
	var ring := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	draw_circle(at + Vector2.DOWN, radius - 0.5, INK, true, -1, true)
	draw_circle(at, radius * 0.79, Color("182343") if locked else Color("a00029"), true, -1, true)
	draw_texture_rect(SHADE, ring.grow(3), false, Color("4080b4") if locked else Color("ff1731"))
	draw_texture_rect(BEZEL, ring.grow(1), false)
	if locked:
		draw_arc(at - Vector2(0, 2), 4.0, PI, TAU, 12, LIGHT, 2.8, true)
		draw_rect(Rect2(at - Vector2(7, 2), Vector2(14, 10)), LIGHT)
		draw_circle(at + Vector2(0, 2), 2.0, INK, true, -1, true)
	else:
		var label := str(_count) if _count < 100 else "99+"
		var px := 19 if _count < 10 else (16 if _count < 100 else 13)
		var font := get_theme_font("font")
		var baseline := at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
		var origin := Vector2(at.x - radius, roundf(baseline))
		draw_string_outline(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2, px, 3, Color("800b22"))
		draw_string(font, origin, label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2, px, Color.WHITE)
