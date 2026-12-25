## 뽑기 첫 화면의 배너 캐러셀: 큰 배너가 slide_sec 마다 옆으로 넘어가고(끝에서 처음으로 이어진다), 손으로 끌어 넘길 수 있다.
## 배너 한 장 = 묶음 색 배경 + 빛살 + 대표 그림(둥실) + 딱지 · 제목 · 한 줄 설명 · [가기] 알약. 무료가 남은 배너에는 비취색 "무료" 딱지.
## 살짝 누르면(끌지 않고) picked(id). 아래 점이 지금 몇 번째인지 알려 준다. 순서는 시간으로만 정한다 (balance.json gacha.home).
## 배너 전용 그림(art, 왼쪽이 글자 자리로 비어 있는 가로 그림)이 있으면 그 그림을 깔고, 없으면 색 배경 + 빛살 + 대표 그림(texture).
## 원화 위에는 계절마다 다른 빛가루와 바람을 얹고 보석 · 금속에 맞춰 반짝인다. 양옆의 화살촉과 아래 점은 넘김 표시.
## 배너 사전: { id, kicker, title, sub, color, texture, art, tail(딱지 옆 글: 남은 날 등), free }
class_name GachaCarousel
extends Control

signal picked(id: String)

const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const Art := preload("res://game/app/pages/collection_art.gd")
const Card := preload("res://game/app/pages/summon_card.gd")
const LateArt := preload("res://game/ui/late_art.gd")
## 이보다 높으면(가로 화면) 그림을 칸 전체에 깔고 글은 아래에 모은다
const TALL := 420.0
const SKY_TOP := Color(0.05, 0.05, 0.14)
const SKY_LOW := Color(0.1, 0.09, 0.24)
const ART_AT := Vector2(0.73, 0.5)
const ART_SHARE := Vector2(0.44, 0.78)
const TEXT_LEFT := 47.0
const TEXT_SHARE := 0.43
const TITLE_SIZES: Array[int] = [52, 48, 44, 40, 36, 32, 28, 24]
const SUB_SIZES: Array[int] = [24, 22, 20, 18, 16, 14]
const KICKER_SIZE := 19
const GO_SIZE := 23
const Trim := preload("res://game/app/pages/summon_trim.gd")
const RAYS := 10
const TAP_SLOP := 14.0
const FLICK_SHARE := 0.16
const DOT_GAP := 20.0
const ACTIVE_SPAN := 24.0
const RAYS_ART := "res://art/gacha/rays_wide.png"
const DOT_ART := "res://art/gacha/spark_dot.png"
const STAR_ART := "res://art/gacha/spark_star.png"
## 원화의 지팡이 수정 · 장식 · 금속 모서리 위치 (원본 너비와 높이에 대한 비율)
const HIGHLIGHTS := {
	"season_frost": [Vector2(0.508, 0.255), Vector2(0.753, 0.116), Vector2(0.485, 0.825)],
	"season_ember": [Vector2(0.65, 0.24), Vector2(0.922, 0.75), Vector2(0.595, 0.375)],
	"season_harvest": [Vector2(0.62, 0.181), Vector2(0.731, 0.669)],
	"season_storm": [Vector2(0.805, 0.225), Vector2(0.553, 0.314), Vector2(0.912, 0.734)],
	"pool_character": [Vector2(0.53, 0.445), Vector2(0.865, 0.461), Vector2(0.344, 0.892)],
	"pool_weapon": [Vector2(0.788, 0.196), Vector2(0.525, 0.24), Vector2(0.667, 0.421)],
	"pool_part": [Vector2(0.713, 0.454), Vector2(0.812, 0.106), Vector2(0.669, 0.272)],
	"free": [Vector2(0.615, 0.511), Vector2(0.884, 0.408), Vector2(0.498, 0.128)],
}

var _slides: Array[Dictionary] = []
var _pos := 0.0
var _from := 0.0
var _to := 0.0
var _move_t := -1.0
var _idle_t := 0.0
var _t := 0.0
var _dragging := false
var _drag_from := 0.0
var _drag_y := 0.0
var _cta := Rect2()
var _drag_pos := 0.0
var _dragged := 0.0
var _go_text := ""
var _free_text := ""
var _cfg: Dictionary = {}
## 큰 배너에서 쓰는 용사 원본 (용사 → 그림). 화면을 떠나면 놓는다
var _big: Dictionary[String, Texture2D] = {}
var _rays: Texture2D
var _dot: Texture2D
var _star: Texture2D
var _track := UiTheme.box(Color(0.03, 0.03, 0.12, 0.74), Color(1, 1, 1, 0.2), 1, 0, 12)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cfg = GameDB.bal("gacha.home", {})
	_rays = load(RAYS_ART) as Texture2D if ResourceLoader.exists(RAYS_ART) else null
	_dot = load(DOT_ART) as Texture2D if ResourceLoader.exists(DOT_ART) else null
	_star = load(STAR_ART) as Texture2D if ResourceLoader.exists(STAR_ART) else null
	_go_text = T.t("gacha.go")
	_free_text = T.t("gacha.pull.free")
	visibility_changed.connect(_release_big)


func _release_big() -> void:
	if not is_visible_in_tree():
		for hero: String in _big:
			LateArt.drop(Art.ROOT + hero + ".png")
		_big.clear()


func _load_big() -> void:
	for slide: Dictionary in _slides:
		var hero := str(slide.get("hero", ""))
		if hero == "" or slide.get("portrait") == null or _big.get(hero) != null:
			continue
		var path := Art.ROOT + hero + ".png"
		_big[hero] = LateArt.take(path) if ResourceLoader.exists(path) else slide["portrait"]


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func set_slides(slides: Array[Dictionary]) -> void:
	_slides = slides
	_pos = fposmod(_pos, maxf(1.0, slides.size()))
	queue_redraw()


func slide_count() -> int:
	return _slides.size()


## 지금 가운데에 온 배너 번호
func index() -> int:
	return posmod(roundi(_pos), maxi(1, _slides.size()))


func current_id() -> String:
	return str(_slides[index()]["id"]) if not _slides.is_empty() else ""


func is_moving() -> bool:
	return _move_t >= 0.0


## 옆 배너로 (step = +1 다음, −1 이전)
func go(step: int) -> void:
	if _slides.size() < 2:
		return
	_from = _pos
	_to = roundf(_pos) + step
	_move_t = 0.0
	_idle_t = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _slides.is_empty():
		return
	_t += delta
	if size.y >= TALL:
		_load_big()
	if _dragging:
		queue_redraw()
		return
	if _move_t >= 0.0:
		_move_t += delta
		var k := clampf(_move_t / maxf(0.001, _n("move_sec")), 0.0, 1.0)
		_pos = lerpf(_from, _to, 1.0 - pow(1.0 - k, 3.0))
		if k >= 1.0:
			_move_t = -1.0
			_pos = fposmod(_to, float(_slides.size()))
	else:
		_idle_t += delta
		if _idle_t >= _n("slide_sec"):
			go(1)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var button := event as InputEventMouseButton
		if button.pressed:
			_dragging = true
			_move_t = -1.0
			_drag_from = button.position.x
			_drag_y = button.position.y
			_drag_pos = _pos
			_dragged = 0.0
		elif _dragging:
			_release(button.position)
	elif event is InputEventMouseMotion and _dragging:
		var dx := (event as InputEventMouseMotion).position.x - _drag_from
		_dragged = maxf(_dragged, maxf(absf(dx), absf(event.position.y - _drag_y)))
		_pos = _drag_pos - dx / maxf(1.0, size.x)


func cta_rect() -> Rect2:
	return _cta


func _release(point: Vector2) -> void:
	var x := point.x
	_dragging = false
	_idle_t = 0.0
	if _dragged <= TAP_SLOP and Rect2(Vector2.ZERO, size).has_point(point):
		_pos = roundf(_drag_pos)
		if x < 40 or x > size.x - 40:
			go(-1 if x < 40 else 1)
		else:
			tap()
		return
	var moved := (_drag_from - x) / maxf(1.0, size.x)
	_from = _pos
	_to = roundf(_drag_pos) + (signf(moved) if absf(moved) >= FLICK_SHARE else 0.0)
	_move_t = 0.0


## 지금 배너를 고른다
func tap() -> void:
	if not _slides.is_empty():
		Sfx.play("click")
		picked.emit(current_id())


func _draw() -> void:
	if _slides.is_empty() or size.x < 2.0 or size.y < 2.0:
		return
	var count := _slides.size()
	var first := floori(_pos)
	for i: int in [first, first + 1]:
		var shift := (i - _pos) * size.x
		if absf(shift) < size.x:
			_draw_slide(_slides[posmod(i, count)], shift)
	if count > 1:
		_draw_pager(count)
		_draw_chevrons()


## 배너가 움직인 거리만큼 금빛 표시가 다음 점으로 옮겨 간다. 마지막과 처음 사이도 같은 길이.
func _draw_pager(count: int) -> void:
	var width := (count - 1) * DOT_GAP + ACTIVE_SPAN
	var at := Vector2((size.x - width) * 0.5 + 38, size.y - 19.0)
	if size.y >= TALL:
		at = Vector2(size.x - width - 46, size.y - 53.0)
	_track.draw(get_canvas_item(), Rect2(at - Vector2(15, 11), Vector2(width + 30, 22)))
	for i: int in count:
		var distance := absf(fposmod(i - _pos + count * 0.5, count) - count * 0.5)
		var weight := 1.0 - smoothstep(0.0, 1.0, distance)
		var span := ACTIVE_SPAN * weight
		var tint := Color(0.84, 0.86, 1.0, 0.7).lerp(UiTheme.GOLD, weight)
		var radius := 4.0 + weight
		draw_circle(at, radius, tint, true, -1.0, true)
		if span > 0.01:
			draw_line(at, at + Vector2(span, 0), tint, radius * 2.0)
			draw_circle(at + Vector2(span, 0), radius, tint, true, -1.0, true)
		at.x += DOT_GAP + span


func _draw_slide(slide: Dictionary, shift: float) -> void:
	var tint := Color(slide.get("color", Color.WHITE))
	var whole := Rect2(Vector2(shift, 0), size)
	var banner: Texture2D = slide.get("art")
	if slide.get("portrait") != null:
		_draw_season(slide, whole, tint)
	elif banner != null:
		_draw_banner(banner, whole, tint)
	else:
		_draw_plain(slide, shift, tint)
	var font := get_theme_font("font", "Label")
	var tall := size.y >= TALL
	var width := size.x - TEXT_LEFT * 2.0 if tall else size.x * TEXT_SHARE
	var x := shift + (34.0 if tall else TEXT_LEFT)
	var compact := size.y < 240.0
	var top := 26.0 if tall else size.y * (0.04 if compact else 0.085)
	var kicker := str(slide.get("kicker", ""))
	var kicker_w := font.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, KICKER_SIZE).x + 22.0
	var tag := Rect2(Vector2(x, top), Vector2(kicker_w, KICKER_SIZE + 14.0))
	UiTheme.box(tint, UiTheme.INK, 2, 0, 12).draw(get_canvas_item(), tag)
	draw_string(font, tag.position + Vector2(0, KICKER_SIZE + 4.0), kicker, HORIZONTAL_ALIGNMENT_CENTER, kicker_w, KICKER_SIZE, UiTheme.INK)
	var next_x := tag.end.x + 8.0
	var tail := str(slide.get("tail", ""))
	if tail != "":
		var tail_w := font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, KICKER_SIZE).x + 22.0
		var tail_tag := Rect2(Vector2(next_x, top), Vector2(tail_w, KICKER_SIZE + 14.0))
		UiTheme.box(Color(0.04, 0.04, 0.12, 0.85), tint, 2, 0, 12).draw(get_canvas_item(), tail_tag)
		draw_string(font, tail_tag.position + Vector2(0, KICKER_SIZE + 4.0), tail, HORIZONTAL_ALIGNMENT_CENTER, tail_w, KICKER_SIZE, Color.WHITE)
		next_x = tail_tag.end.x + 8.0
	if bool(slide.get("free", false)):
		var free_w := font.get_string_size(_free_text, HORIZONTAL_ALIGNMENT_LEFT, -1, KICKER_SIZE).x + 22.0
		var badge := Rect2(Vector2(next_x, top), Vector2(free_w, KICKER_SIZE + 14.0))
		UiTheme.box(Color("046164"), ShopSkin.MINT, 2, 0, 12).draw(get_canvas_item(), badge)
		draw_string(font, badge.position + Vector2(0, KICKER_SIZE + 4.0), _free_text, HORIZONTAL_ALIGNMENT_CENTER, free_w, KICKER_SIZE, Color.WHITE)
	var title := str(slide.get("title", ""))
	var title_size := mini(32 if size.y < 186 else 40 if compact else 52, Card.fit_size(font, title, width, TITLE_SIZES))
	var title_at := Vector2(x, size.y - 148.0 if tall else size.y * 0.34 + title_size * 0.32)
	draw_string_outline(font, title_at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 9, UiTheme.INK)
	draw_string(font, title_at + Vector2(0, 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, UiTheme.GOLD_DARK)
	draw_string(font, title_at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, UiTheme.GOLD.lightened(0.23))
	var sub := str(slide.get("sub", ""))
	var sub_size := mini(20 if compact else 24, Card.fit_size(font, sub, width, SUB_SIZES))
	var sub_at := Vector2(x, size.y - 106.0 if tall else size.y * 0.52 + sub_size * 0.32)
	draw_string_outline(font, sub_at, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, 6, UiTheme.INK)
	draw_string(font, sub_at, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, UiTheme.TEXT)
	var px := 22 if compact else GO_SIZE
	var go_w := clampf(font.get_string_size(_go_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 90.0, 194.0, 234.0)
	var go_h := float(Trim.LINK_HEIGHT)
	var bounds := Rect2(x - 2, size.y - go_h - 25 if tall else minf(size.y * 0.63, size.y - go_h - 9), go_w, go_h)
	if absf(shift) < 0.5:
		_cta = bounds
	var down := _dragging and _dragged <= TAP_SLOP and _drag_from > 40 and _drag_from < size.x - 40
	var face := Trim.plate(self, bounds, Trim.Style.GOLD, down, false)
	var mid := face.get_center().y
	var letter := Vector2(face.position.x, mid + (font.get_ascent(px) - font.get_descent(px)) * 0.5).round()
	draw_string(font, letter + Vector2.DOWN, _go_text, HORIZONTAL_ALIGNMENT_CENTER, face.size.x - 16, px, Trim.LIGHT)
	draw_string(font, letter, _go_text, HORIZONTAL_ALIGNMENT_CENTER, face.size.x - 16, px, Color("49220c"))
	Trim.arrow(self, Vector2(face.end.x - 15, mid), Trim.LIGHT, 0.82)


## 가로 화면의 큰 배너: 용사 원본을 칸 전체에
func _draw_season_tall(slide: Dictionary, whole: Rect2, tint: Color) -> void:
	var hero := str(slide["hero"])
	var art: Texture2D = _big.get(hero)
	SummonSkin.paint(self, art if art != null else slide["portrait"], whole, SummonSkin.eyes(hero), Vector2(0.53, 0.35),
			1.03 + 0.015 * sin(_t * 0.8), 0.01)
	_draw_lights(slide["season_key"], whole.position, size, tint)
	_foot(whole)


func _foot(whole: Rect2) -> void:
	var ink := Color("0c1028")
	SummonSkin.vignette(self, Rect2(whole.position, Vector2(size.x, 96)), Color(ink, 0.55), Color(ink, 0))
	SummonSkin.vignette(self, Rect2(whole.position + Vector2(0, size.y - 330), Vector2(size.x, 170)), Color(ink, 0), Color(ink, 0.86))
	SummonSkin.vignette(self, Rect2(whole.position + Vector2(0, size.y - 160), Vector2(size.x, 160)), Color(ink, 0.86), Color(ink, 0.97))


func _draw_season(slide: Dictionary, whole: Rect2, tint: Color) -> void:
	if size.y >= TALL:
		_draw_season_tall(slide, whole, tint)
		return
	var mid := whole.position + size * Vector2(0.36, 0.52)
	SummonSkin.vignette(self, whole, Color("131631"), Color("271638").lerp(tint, 0.22), true)
	var radius := minf(size.y * 0.88, size.x * 0.34)
	draw_set_transform(mid, _t * 0.09)
	draw_texture_rect(ShopArt.RING, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(tint, 0.34))
	draw_set_transform(Vector2.ZERO)
	var region := Rect2(whole.position + Vector2(size.x * 0.36, 0), size * Vector2(0.64, 1))
	SummonSkin.paint(self, slide["portrait"], region, SummonSkin.eyes(slide["hero"]), Vector2(0.59, 0.44), 1.06 + 0.022 * sin(_t), 0.38)
	SummonSkin.vignette(self, Rect2(whole.position, size * Vector2(0.64, 1)), Color("0c1028d0"), Color("0c102800"), true)
	SummonSkin.vignette(self, Rect2(whole.position + Vector2(0, size.y * 0.71), size * Vector2(1, 0.29)), Color("0c102800"), Color("0c10289f"))
	_draw_lights(slide["season_key"], whole.position, size, tint)


## 원화 위아래를 유지한 채 오른쪽에 붙인다. 넓은 화면에서는 왼쪽 밤하늘만 늘린다.
func _draw_banner(banner: Texture2D, whole: Rect2, tint: Color) -> void:
	var full := banner.get_size()
	var width := minf(size.x, full.aspect() * size.y)
	var dst := Rect2(Vector2(whole.end.x - width, 0), Vector2(width, size.y))
	var zoom := 1.012 + 0.012 * sin(_t * 0.85)
	var src := Rect2(Vector2.ZERO, dst.size * (full.y / size.y / zoom))
	var tall := size.y >= TALL
	src.position = (full - src.size) * Vector2(0.86 if tall and width >= size.x else 1.0, 0.5)
	var shade := SKY_TOP.lerp(tint, 0.035)
	draw_rect(whole, shade)
	draw_texture_rect_region(banner, dst, src)
	var key := banner.resource_path.get_file().get_basename()
	var span := full * (dst.size.y / src.size.y)
	var origin := dst.position - src.position * (dst.size.y / src.size.y)
	_draw_lights(key, origin, span, tint)
	if tall:
		_foot(whole)
		return
	var boundary := dst.position.x + width * 0.21
	var clear := boundary + width * 0.37
	var middle := Color(shade, 0.75)
	draw_polygon(PackedVector2Array([dst.position, Vector2(boundary, 0), Vector2(boundary, size.y), Vector2(dst.position.x, size.y)]),
			PackedColorArray([shade, middle, middle, shade]))
	draw_polygon(PackedVector2Array([Vector2(boundary, 0), Vector2(clear, 0), Vector2(clear, size.y), Vector2(boundary, size.y)]),
			PackedColorArray([middle, Color(shade, 0), Color(shade, 0), middle]))
	draw_rect(Rect2(whole.position + Vector2(0, size.y - 3.0), Vector2(size.x, 3.0)), Color(tint, 0.8))


## 원화와 같은 좌표로 조명과 입자를 움직인다. 얼굴을 지날 때는 빛가루가 부드럽게 사라진다.
func _draw_lights(key: String, origin: Vector2, span: Vector2, tint: Color) -> void:
	var warm := key in ["season_ember", "pool_weapon"]
	var snow := key == "season_frost"
	var rain := key == "season_storm"
	var leaves := key == "season_harvest"
	var hue := UiTheme.GOLD if key == "free" else tint
	var points: Array = HIGHLIGHTS.get(key, [])
	var figure := size.y >= TALL and (key == "pool_character" or key.begins_with("season_"))
	if figure:
		points = []
	for i: int in points.size():
		var at := origin + Vector2(points[i]) * span
		var pulse := 0.5 + 0.5 * sin(_t * 2.4 + 2.1 * i)
		var flare := pulse * pulse * pulse
		var side := 146.0 if i == 0 else 80.0
		_lamp(_dot, at, side, Color(hue, 0.15 + 0.4 * pulse))
		_lamp(_star, at, side * (0.38 + flare * 0.52), Color(hue.lightened(0.8), flare))
	var speed := 0.68 if rain else (0.31 if warm else 0.15)
	for i: int in 24:
		var depth := fmod(i * 0.373, 1.0)
		var phase := fmod(i * 0.414 + _t * speed * (0.72 + depth), 1.0)
		var x := 0.27 + 0.65 * fmod(i * 0.618, 1.0)
		var wave := sin(_t * 1.65 + i * 3.7)
		x += (0.5 - phase) * 0.15 if rain else wave * (0.055 if leaves else 0.025)
		var uv := Vector2(x, phase if snow or rain or leaves else 1.0 - phase)
		var alpha := sin(phase * PI) * (0.55 + 0.4 * depth) * smoothstep(0.24, 0.46, x)
		if figure:
			alpha *= smoothstep(0.22, 0.36, (uv - Vector2(0.53, 0.36)).length())
		elif key == "pool_character":
			alpha *= smoothstep(0.37, 0.55, uv.y)
		elif key.begins_with("season_"):
			var face := Vector2(0.62, 0.63) if rain else Vector2(0.74, 0.45)
			alpha *= smoothstep(0.28, 0.41, ((uv - face) * Vector2(2.0, 1.0)).length())
		if alpha < 0.035:
			continue
		var at := origin + uv * span
		var r := 1.5 + depth * 2.5
		var color := Color(hue.lightened(0.52), alpha)
		if rain:
			draw_line(at, at + Vector2(-5, 13) * r * 0.4, Color(color, alpha * 0.55), 1.4, true)
		elif leaves or warm:
			var axis := Vector2.UP.rotated(wave * (1.7 if leaves else 0.45)) * r * 1.8
			var side := axis.orthogonal() * (0.5 if leaves else 0.25)
			draw_colored_polygon(PackedVector2Array([at - axis, at + side, at + axis, at - side]),
					Color(1.0, 0.49 + depth * 0.35, 0.12, alpha))
		else:
			_lamp(_star if i % 4 == 0 else _dot, at, r * (12.0 if i % 4 == 0 else 5.5), color)
			if snow:
				draw_circle(at, r * 0.64, color, true, -1.0, true)


func _lamp(tex: Texture2D, at: Vector2, side: float, color: Color) -> void:
	if tex != null:
		draw_texture_rect(tex, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, color)


## 그림이 없는 배너: 묶음 색 배경 + 도는 빛살 + 대표 그림
func _draw_plain(slide: Dictionary, shift: float, tint: Color) -> void:
	var low := SKY_LOW.lerp(tint, 0.3)
	draw_polygon(PackedVector2Array([Vector2(shift, 0), Vector2(shift + size.x, 0), Vector2(shift + size.x, size.y), Vector2(shift, size.y)]),
			PackedColorArray([SKY_TOP, SKY_TOP.lerp(tint, 0.18), low, SKY_LOW]))
	var art := Vector2(shift + size.x * ART_AT.x, size.y * ART_AT.y)
	var reach := size.x * (1.0 - ART_AT.x)
	if _rays != null:
		draw_set_transform(art, _t * 0.2, Vector2.ONE)
		draw_texture_rect(_rays, Rect2(-Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false, Color(tint, 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i: int in (0 if _rays != null else RAYS):
		var a := _t * 0.2 + TAU * i / RAYS
		draw_colored_polygon(PackedVector2Array([art, art + Vector2.RIGHT.rotated(a - 0.09) * reach, art + Vector2.RIGHT.rotated(a + 0.09) * reach]), Color(tint, 0.1))
	var room := size * ART_SHARE
	for i: int in 5:
		draw_circle(art, room.y * (0.6 - i * 0.09), Color(tint, 0.06))
	var tex: Texture2D = slide.get("texture")
	if tex != null:
		var fit := minf(room.x / tex.get_width(), room.y / tex.get_height())
		var pic := Vector2(tex.get_size()) * fit
		draw_texture_rect(tex, Rect2(art - pic * 0.5 + Vector2(0, sin(_t * 2.2) * 8.0), pic), false)


## 양옆 화살촉 (넘길 수 있다는 표시, 살짝 좌우로 흔들린다)
func _draw_chevrons() -> void:
	var nudge := sin(_t * 2.4) * 1.75
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 12.0 + nudge), size.y * 0.5)
		var back := tip - Vector2(side * 10.0, 0)
		var shape := PackedVector2Array([back + Vector2(0, -13.0), tip, back + Vector2(0, 13.0)])
		draw_polyline(shape, Color(UiTheme.INK, 0.8), 9.0, true)
		draw_polyline(shape, Color(1, 0.92, 0.67, 0.94), 4.0, true)
