## 레이드의 패턴 판 (docs/HUD_LAYOUT.md 「레이드」): 시계 바로 아래 가운데. 왼쪽 자리 = 무엇이 오는가(그림), 가운데 = 이름과 할 일, 오른쪽 자리 = 남은 초. 양끝의 자리가 같아 시계와 한 축으로 대칭이다.
## 진홍 판 = 피하는 것 · 남색 판 = 밟거나 때리는 것. 화살은 몸을 옮길 쪽을 가리킨다 (‹ › 밖으로 · › ‹ 안으로 · 한쪽으로).
## 시각은 모두 판정이 쓰는 RaidTimeline 에서 온다. 따로 도는 시계가 없으므로 멈추면 같이 멈춘다.
extends Control

const SOCKET_GO := preload("res://art/ui/battle/crest_ally.png")
const SOCKET_FLEE := preload("res://art/ui/battle/crest_foe.png")
const SOCKET_HIT := preload("res://art/ui/battle/crest_next.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
## 자리 원화 (px): 그림의 반 · 테의 바깥 반지름 · 에나멜의 반지름
const HALF := 156.0
const RING := 130.0
const ENAMEL := 104.0
enum Tone { GO, FLEE, HIT, REST }
enum Way { NONE, OUT, IN, LEFT, RIGHT }
## 패턴 → [그림, 말투, 화살]. 글자는 boss.cue.<패턴>(할 일) 과 boss.cue.<패턴>.name(이름)
const LOOKS: Dictionary[String, Array] = {
	"moon_soon": [preload("res://art/ui/battle/cue_moon.png"), Tone.GO, Way.NONE], "moon": [preload("res://art/ui/battle/cue_moon.png"), Tone.GO, Way.NONE],
	"sun_soon": [preload("res://art/ui/battle/cue_sun.png"), Tone.GO, Way.NONE], "sun": [preload("res://art/ui/battle/cue_sun.png"), Tone.GO, Way.NONE],
	"out": [preload("res://art/ui/battle/cue_out.png"), Tone.FLEE, Way.OUT],
	"sweep_left": [preload("res://art/ui/battle/cue_sweep.png"), Tone.FLEE, Way.LEFT], "sweep_right": [preload("res://art/ui/battle/cue_sweep.png"), Tone.FLEE, Way.RIGHT],
	"meteor": [preload("res://art/ui/battle/cue_meteor.png"), Tone.FLEE, Way.OUT], "rake": [preload("res://art/ui/battle/cue_rake.png"), Tone.FLEE, Way.NONE],
	"cross": [preload("res://art/ui/battle/cue_cross.png"), Tone.FLEE, Way.NONE], "nova": [preload("res://art/ui/battle/cue_nova.png"), Tone.FLEE, Way.OUT],
	"ring": [preload("res://art/ui/battle/cue_ring.png"), Tone.FLEE, Way.IN], "cinder": [preload("res://art/ui/battle/cue_cinder.png"), Tone.FLEE, Way.OUT],
	"open": [preload("res://art/ui/battle/cue_open.png"), Tone.HIT, Way.IN], "fade": [preload("res://art/ui/battle/cue_open.png"), Tone.HIT, Way.IN],
	"miss": [preload("res://art/ui/battle/cue_miss.png"), Tone.REST, Way.NONE], "half": [preload("res://art/ui/battle/cue_miss.png"), Tone.REST, Way.NONE],
	"rest": [preload("res://art/ui/battle/cue_cinder.png"), Tone.HIT, Way.NONE],
}
const IVORY := Color("fff5de")
## 이름 줄의 빛깔 · 남은 시간 테의 빛깔 (Tone 순서)
const TINTS: Array[Color] = [Color("9fe6ff"), Color("ffc79a"), Color("ffdf86"), Color("b9c4dc")]
const HURRY := Color("ff6a4a")
## 갈색 신발은 진홍 위에서 묻히므로 밝힌다
const LEATHER := Color(1.7, 1.6, 1.45)
## 글자: 이름 · 할 일 · 초의 크기 (판의 높이에 대한 몫) · 글과 자리 사이 · 화살이 차지하는 폭
const NAME := 0.235
const ACT := 0.385
const COUNT := 0.60
const AIR := 12.0
const ARROWS := 25.0
const POP_SEC := 0.32
## 이만큼 남으면 초가 달아오르고 박자마다 뛴다
const HURRY_SEC := 3.0

var id := ""
var title: Label
var act: Label
var count: Label
var _timeline: RaidTimeline
var _look: Array = []
var _until := 0.0
var _from := 0.0
var _step := 0
var _round := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title = HudKit.plain("", 15, IVORY)
	act = HudKit.plain("", 24, IVORY)
	count = HudKit.plain("", 34, IVORY)
	for line: Label in [title, act, count]:
		line.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.06, 0.7))
		line.add_theme_constant_override("shadow_offset_x", 0)
		line.add_theme_constant_override("shadow_offset_y", 2)
		add_child(line)
	resized.connect(_arrange)
	hide()


## until = 이 안내가 끝나는 회차 안의 시각 (초), step = 3단계에서 몇 번째 발판인가 (1 · 2, 아니면 0)
func tell(what: String, until: float, step := 0) -> void:
	if _timeline == null or (what == id and step == _step and _round == _timeline.index and is_equal_approx(until, _until)):
		return
	id = what
	_look = LOOKS[what]
	_step = step
	_round = _timeline.index
	_until = until
	_from = _timeline.time
	title.text = T.t("boss.cue.%s.name" % what) if step == 0 else T.t("boss.cue.step", [step])
	title.add_theme_color_override("font_color", TINTS[_tone()])
	act.text = T.t("boss.cue." + what)
	accessibility_description = "%s · %s" % [title.text, act.text]
	show()
	_arrange()


## 회차가 흐른 만큼 초 · 남은 시간 테 · 튀어나옴을 맞춘다
func sync(timeline: RaidTimeline) -> void:
	_timeline = timeline
	if not visible:
		return
	var left := maxf(0.0, _until - timeline.time)
	var words := str(maxi(1, ceili(left)))
	if count.text != words:
		count.text = words
		_fit(count, _ring() * 1.3, size.y * COUNT)
	count.add_theme_color_override("font_color", IVORY.lerp(Color("ffd0b8"), 0.6) if left <= HURRY_SEC else IVORY)
	var grow := 1.0 + 0.10 * _pop() + (0.16 * _beat(left) if _tone() != Tone.REST else 0.0)
	count.scale = Vector2.ONE * grow
	queue_redraw()


func _tone() -> Tone:
	return _look[1]


func _ring() -> float:
	return size.y * 0.66


func _seat(right: bool) -> Vector2:
	return Vector2(size.x - _ring() if right else _ring(), size.y * 0.5)


## 새 안내가 튀어나온 뒤 가라앉는다 (1 → 0)
func _pop() -> float:
	return pow(1.0 - clampf((_timeline.time - _from) / POP_SEC, 0.0, 1.0), 2.0)


## 마지막 몇 초: 초가 바뀔 때마다 한 번 뛴다 (1 → 0)
func _beat(left: float) -> float:
	return pow(fposmod(left, 1.0), 3.0) if left > 0.0 and left <= HURRY_SEC else 0.0


func _arrange() -> void:
	if size.y <= 0.0 or _look.is_empty():
		return
	var ring := _ring()
	var from := ring * 2.0 + AIR
	var room := size.x - from * 2.0
	title.position = Vector2(from, size.y * 0.285 - 16.0)
	title.size = Vector2(room, 32.0)
	_fit(title, room, size.y * NAME)
	act.position = Vector2(from, size.y * 0.635 - 20.0)
	act.size = Vector2(room, 40.0)
	_fit(act, room - (ARROWS * 2.0 if _look[2] != Way.NONE else 0.0), size.y * ACT)
	count.position = _seat(true) - Vector2.ONE * ring
	count.size = Vector2.ONE * ring * 2.0
	count.pivot_offset = Vector2.ONE * ring
	_fit(count, ring * 1.3, size.y * COUNT)
	queue_redraw()


static func _fit(line: Label, room: float, px: float) -> void:
	var now := roundi(px)
	line.add_theme_font_size_override("font_size", now)
	while now > HudKit.MIN_FONT and HudKit.text_width(line) > room:
		now -= 1
		line.add_theme_font_size_override("font_size", now)


func _draw() -> void:
	if _look.is_empty() or _timeline == null:
		return
	var tone := _tone()
	var pop := _pop()
	var ring := _ring()
	var left := maxf(0.0, _until - _timeline.time)
	var share := clampf(left / maxf(0.01, _until - _from), 0.0, 1.0)
	HudPlate.paint(self, "wine" if tone == Tone.FLEE else "navy", Rect2(ring, 0.0, size.x - ring * 2.0, size.y), 0.85)
	if pop > 0.0 and tone != Tone.REST:
		draw_texture_rect(GLOW, Rect2(size.x * 0.12, -size.y * 0.5, size.x * 0.76, size.y * 2.0), false, Color(TINTS[tone], 0.34 * pop * Calm.light()))
	var socket: Texture2D = [SOCKET_GO, SOCKET_FLEE, SOCKET_HIT, SOCKET_GO][tone]
	var half := ring / RING * HALF
	for right: bool in [false, true]:
		var at := _seat(right)
		draw_texture_rect(socket, Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, Color(0.72, 0.76, 0.86) if tone == Tone.REST else Color.WHITE)
	_draw_emblem(ring * (1.0 + 0.30 * pop))
	_draw_left(ring * ENAMEL / RING, share, left)
	_draw_arrows()


## 무엇이 오는가. 휩쓰는 불은 가는 쪽을 보고(원화는 오른쪽에서 왼쪽으로), 발판 위에 서 있는 만큼 테가 찬다
func _draw_emblem(ring: float) -> void:
	var at := _seat(false)
	var art: Texture2D = _look[0]
	var half := ring * 0.76
	if _tone() != Tone.REST:
		draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * ring * 1.1, Vector2.ONE * ring * 2.2), false, Color("ffe7c4", 0.62) if _tone() == Tone.FLEE else Color(TINTS[_tone()], 0.40))
	var flip := id == "sweep_right"
	draw_texture_rect(art, Rect2(at.x - half, at.y - half, -half * 2.0 if flip else half * 2.0, half * 2.0), false, LEATHER if id == "out" else Color.WHITE)
	if _tone() == Tone.GO and _timeline.hold > 0.0:
		var fill := clampf(_timeline.hold / float(_timeline.cfg.hold_sec), 0.0, 1.0)
		draw_arc(at, _ring() * 0.90, -PI * 0.5, TAU * fill - PI * 0.5, 40, Color("f4ffff"), 5.0, true)


## 남은 시간: 에나멜 가장자리를 따라 줄어드는 빛
func _draw_left(r: float, share: float, left: float) -> void:
	var at := _seat(true)
	var tone := TINTS[_tone()]
	if left <= HURRY_SEC and _tone() != Tone.REST:
		tone = tone.lerp(HURRY, 0.75)
	draw_arc(at, r - 2.5, 0.0, TAU, 48, Color(0.03, 0.03, 0.08, 0.62), 5.0, true)
	if share <= 0.0:
		return
	var end := TAU * share - PI * 0.5
	draw_arc(at, r - 2.5, -PI * 0.5, end, 48, tone, 3.6, true)
	var tip := at + Vector2.from_angle(end) * (r - 2.5)
	draw_texture_rect(GLOW, Rect2(tip - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false, Color(tone.lightened(0.5), 0.9))


func _draw_arrows() -> void:
	var way: Way = _look[2]
	if way == Way.NONE:
		return
	var wide := HudKit.text_width(act) * 0.5 + 9.0
	var mid := act.position + act.size * 0.5 + Vector2(0.0, 1.0)
	var slide := 2.6 * sin(_timeline.elapsed * TAU * 1.6)
	var tall := size.y * 0.115
	for side: float in [-1.0, 1.0]:
		var dir := side
		match way:
			Way.IN:
				dir = -side
			Way.LEFT:
				dir = -1.0
			Way.RIGHT:
				dir = 1.0
		for n: int in 2:
			var tip := mid + Vector2(side * (wide + 4.0 + n * 8.0) + dir * (3.0 + slide), 0.0)
			var back := tip - Vector2(dir * tall * 0.8, 0.0)
			draw_polyline(PackedVector2Array([back + Vector2(0.0, -tall), tip, back + Vector2(0.0, tall)]), Color(TINTS[_tone()], 0.95 if (n == 0) == (dir != side) else 0.6), 3.0, true)
