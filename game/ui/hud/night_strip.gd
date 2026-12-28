## 긴 밤의 상황판 (미니맵 아래, Hud 가 끼운다): 열린 틈 · 밤에 새겨진 변이 · 밤이 익숙해진 공격.
##   틈: 너머의 시대가 비치는 둥근 창, 둘레의 고리 = 남은 시간, 이름과 문지기 체력
##   변이: 그 시대의 빛깔 메달 + 버릇 표시, 겹치면 점이 는다 / 익숙해진 공격: 그 타워의 그림 + 단계 점
## 규칙은 모른다. NightWatch 의 틈 목록과 NightWard 를 읽어 그리기만 한다.
extends Control

const WORLDS := preload("res://art/fx/rift_worlds.png")
const CELL := Vector2(384, 576)
const TOWERS := { "pierce": "tower_arrow", "crush": "tower_cannon", "magic": "tower_laser" }
const BLADE := preload("res://art/ui/icons/weapon.png")
const WIDTH := 232.0
const RIFT_HEIGHT := 62.0
const EYE := 27.0
const MEDAL := 17.0
const STEP := 42.0
const NAME_FONT := 19
const CLOCK_FONT := 22
const PALE := Color("f3eaff")
const DANGER := Color("ff6a4d")
## 마지막 몇 초는 초마다 째깍인다
const LAST_SEC := 5.0
const POP_SEC := 0.5
## 다시 그리는 간격 (초). 둥근 테와 글자를 매 프레임 새로 짜지 않는다
const DRAW_SEC := 0.06

var night: NightWatch
var _pops: Dictionary[String, float] = {}
var _ticked := 0
var _wait := 0.0
## 단단해진 공격 → 그 타워의 그림 (그릴 때마다 찾지 않게 붙들어 둔다)
var _tower_art: Dictionary[String, Texture2D] = {}
var _window := maxf(1.0, float(GameDB.bal("endless.rift.window_sec", 30.0)))
var _omen := maxf(0.1, float(GameDB.bal("endless.rift.omen_sec", 4.0)))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(WIDTH, 10.0)


func _ready() -> void:
	Events.night_scarred.connect(func(world: Dictionary, _stacks: int) -> void: _pops[str(world["trait"])] = 1.0)
	Events.night_hardened.connect(func(strike: String, _level: int) -> void: _pops[strike] = 1.0)


## 미니맵 바로 아래에 붙는다
func follow(minimap: Rect2) -> void:
	position = Vector2(minimap.position.x - 5.0, minimap.end.y + 12.0)


func _process(delta: float) -> void:
	if night == null:
		return
	for key: String in _pops.keys():
		_pops[key] -= delta / POP_SEC
		if _pops[key] <= 0.0:
			_pops.erase(key)
	var soonest := INF
	for rift: Dictionary in night.rifts:
		if rift["phase"] == NightWatch.Phase.OPEN:
			soonest = minf(soonest, float(rift["left"]))
	var beat := ceili(soonest) if soonest <= LAST_SEC else 0
	if beat != _ticked:
		_ticked = beat
		if beat > 0:
			Sfx.play("raid_tick")
	_wait -= delta
	if _wait <= 0.0 or not _pops.is_empty():
		_wait = DRAW_SEC
		queue_redraw()


func _draw() -> void:
	if night == null:
		return
	var y := 0.0
	for rift: Dictionary in night.rifts:
		if rift["phase"] == NightWatch.Phase.SHUT:
			continue
		_rift(rift, y)
		y += RIFT_HEIGHT + 6.0
	var x := MEDAL + 4.0
	y += MEDAL + 4.0
	for world: Dictionary in GameDB.endless_rifts:
		var stacks := int(night.ward.scars.get(str(world["trait"]), 0))
		if stacks > 0:
			_scar(world, stacks, Vector2(x, y))
			x += STEP
	if x > MEDAL + 4.0:
		y += STEP + 4.0
		x = MEDAL + 4.0
	for strike: String in night.ward.hard:
		_hard(strike, night.ward.hard[strike], Vector2(x, y))
		x += STEP


func _rift(rift: Dictionary, y: float) -> void:
	var world: Dictionary = rift["world"]
	var hue := Color(str(world["color"]))
	var open: bool = rift["phase"] == NightWatch.Phase.OPEN
	var left := clampf(float(rift["left"]) / _window, 0.0, 1.0) if open else 0.0
	var heat := smoothstep(0.35, 0.0, left) if open else 0.0
	var mid := Vector2(EYE + 4.0, y + RIFT_HEIGHT * 0.5)
	var plate := Rect2(mid.x, y + 9.0, WIDTH - mid.x, RIFT_HEIGHT - 18.0)
	HudPlate.paint(self, "navy", plate, 0.65)
	_eye(int(world["view"]), mid, EYE)
	draw_arc(mid, EYE + 1.5, 0.0, TAU, 48, Color(0.03, 0.03, 0.09, 0.9), 6.0, true)
	var tone := hue.lerp(DANGER, heat)
	if open:
		draw_arc(mid, EYE + 1.5, -PI * 0.5 + TAU * (1.0 - left), PI * 1.5, 48, tone, 4.0, true)
	else:
		var near := clampf(1.0 - (float(rift["at"]) - night.ward.clock) / _omen, 0.0, 1.0)
		draw_arc(mid, EYE + 1.5, -PI * 0.5, -PI * 0.5 + TAU * near, 48, Color(tone, 0.6), 4.0, true)
	var text_x := mid.x + EYE + 10.0
	var font := get_theme_font("font", "Label")
	var name_text := T.t("night.world.%s.name" % world["id"])
	var clock := "%d" % ceili(float(rift["left"])) if open else "..."
	var clock_w := font.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, CLOCK_FONT).x
	var room := plate.end.x - 18.0 - clock_w - 6.0 - text_x
	var px := NAME_FONT
	px = FitText.size(font, name_text, px, 12, room)
	_write(font, Vector2(text_x, plate.position.y + 21.0), name_text, px, PALE)
	var beat := 1.0 + 0.16 * heat * maxf(0.0, sin(float(rift["left"]) * TAU))
	_write(font, Vector2(plate.end.x - 18.0 - clock_w * beat, plate.position.y + 23.0), clock, roundi(CLOCK_FONT * beat), PALE.lerp(DANGER, heat))
	var bar := Rect2(text_x, plate.end.y - 13.0, plate.end.x - 18.0 - text_x, 6.0)
	draw_rect(bar.grow(1.5), Color(0.0, 0.0, 0.05, 0.85))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * (NightWatch.keeper_ratio(rift) if open else 1.0), bar.size.y)), hue if open else Color(hue, 0.35))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * (NightWatch.keeper_ratio(rift) if open else 1.0), 2.0)), Color(1.0, 1.0, 1.0, 0.45))


## 둥근 창: 그림 한 칸의 가운데를 원으로 오려 그린다
func _eye(view: int, at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var sheet := WORLDS.get_size()
	var center := Vector2((view + 0.5) * CELL.x, CELL.y * 0.42)
	for i: int in 36:
		var way := Vector2.from_angle(TAU * i / 36.0)
		points.append(at + way * radius)
		uvs.append((center + way * CELL.x * 0.42) / sheet)
	draw_colored_polygon(points, Color.WHITE, uvs, WORLDS)


func _medal(at: Vector2, hue: Color, key: String) -> float:
	var pop := 1.0 + 0.55 * float(_pops.get(key, 0.0))
	var r := MEDAL * pop
	draw_circle(at, r + 3.0, Color(0.03, 0.03, 0.09, 0.85), true, -1, true)
	draw_circle(at, r, hue.darkened(0.62), true, -1, true)
	draw_arc(at, r, 0.0, TAU, 32, hue, 2.5, true)
	return r


func _dots(count: int, at: Vector2, hue: Color) -> void:
	for i: int in count:
		var p := at + Vector2((float(i) - (count - 1) * 0.5) * 7.0, MEDAL + 6.0)
		draw_circle(p, 3.6, Color(0.03, 0.03, 0.09, 0.9), true, -1, true)
		draw_circle(p, 2.5, hue.lightened(0.25), true, -1, true)


func _scar(world: Dictionary, stacks: int, at: Vector2) -> void:
	var hue := Color(str(world["color"]))
	var id := str(world["trait"])
	var r := _medal(at, hue, id)
	_mark(id, at, r * 0.62, hue.lightened(0.55))
	if stacks > 1:
		_dots(stacks, at, hue)


func _hard(strike: String, level: int, at: Vector2) -> void:
	var r := _medal(at, Color("ffb765"), strike)
	if not _tower_art.has(strike):
		_tower_art[strike] = load("res://art/sprites/%s/frame_00.png" % TOWERS[strike]) as Texture2D if TOWERS.has(strike) else BLADE
	var tex := _tower_art[strike]
	var span := tex.get_size() * (r * 1.7 / maxf(tex.get_width(), tex.get_height()))
	draw_texture_rect(tex, Rect2(at - span * 0.5, span), false)
	_dots(level, at, Color("ffb765"))


## 버릇의 표시: 방패 · 아무는 십자 · 겹화살 · 갈라진 마름모 · 날개 · 엇갈린 칼
func _mark(id: String, at: Vector2, s: float, ink: Color) -> void:
	match id:
		"tough":
			draw_colored_polygon(PackedVector2Array([at + Vector2(-0.8, -0.8) * s, at + Vector2(0.0, -1.05) * s, at + Vector2(0.8, -0.8) * s, at + Vector2(0.72, 0.2) * s,
					at + Vector2(0.0, 1.05) * s, at + Vector2(-0.72, 0.2) * s]), ink)
		"mend":
			draw_rect(Rect2(at + Vector2(-0.28, -0.9) * s, Vector2(0.56, 1.8) * s), ink)
			draw_rect(Rect2(at + Vector2(-0.9, -0.28) * s, Vector2(1.8, 0.56) * s), ink)
		"rush":
			for k: float in [-0.75, 0.1]:
				draw_polyline(PackedVector2Array([at + Vector2(k, -0.8) * s, at + Vector2(k + 0.72, 0.0) * s, at + Vector2(k, 0.8) * s]), ink, s * 0.36, true)
		"split":
			for k: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([at + Vector2(0.14 * k, -0.95) * s, at + Vector2(0.95 * k, 0.0) * s, at + Vector2(0.14 * k, 0.95) * s]), ink)
		"wrath":
			for k: float in [-1.0, 1.0]:
				draw_line(at + Vector2(-0.8 * k, 0.85) * s, at + Vector2(0.75 * k, -0.95) * s, ink, s * 0.3, true)
				draw_line(at + Vector2(-0.95 * k, 0.2) * s, at + Vector2(-0.2 * k, 0.75) * s, ink, s * 0.24, true)
		"quick":
			for k: int in 3:
				var y := (float(k) - 1.0) * 0.62
				draw_line(at + Vector2(-0.95 + 0.3 * k, y) * s, at + Vector2(0.95 - 0.12 * k, y - 0.22) * s, ink, s * 0.3, true)


func _write(font: Font, at: Vector2, text: String, px: int, ink: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.04, 0.03, 0.1, 0.95))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
