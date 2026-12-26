## 레이드에서 용의 날개(unit_bar.gd) 위에 겹치는 것: 세 겹 비늘의 이음매 · 단계 표지 · 표정. 패턴 안내는 raid_cue.gd.
## 용의 세 겹 비늘은 시계 쪽 끝부터 소진된다. 겹을 깬 뒤 실제로 회차가 넘어갈 때 단계가 바뀐다.
extends Control

const UnitBar := preload("res://game/ui/hud/unit_bar.gd")
const GOLD := Color("ffe197")
const PORTRAIT := preload("res://art/raid/seal.png")
## 원화의 얼굴은 둘레에 빈자리가 있어 그만큼 키운다
const FACE_GROW := 1.17
## seal.png 의 칸 순서 (tools/art/dragon_portrait.py 의 FACES). 정면 얼굴(WATCH · SNARL · ROAR)은 두 눈이 같은 자리에 있어 눈빛을 얹는다.
enum Face { WATCH, BROKEN, SNARL, ROAR, FIRE }
const FLARE := preload("res://art/gacha/spark_dot.png")
## 용이 불을 뿜는 때
const FIRE: Array[String] = ["out", "sweep_left", "sweep_right", "meteor", "rake", "cross", "nova", "ring", "cinder"]

var _row: UnitBar
var _edges := PackedFloat64Array([0.0, 0.35, 0.70, 1.0])
var _cycle: RaidTimeline
var _phase := 0
var _what := ""
var _faces: Array[AtlasTexture] = []


## what = 지금 떠 있는 패턴 (raid_cue.gd 의 id)
func sync(timeline: RaidTimeline, what: String) -> void:
	_cycle = timeline
	_what = what
	size = _row.size
	_enter_phase(timeline.phase)
	_row.show_face(_faces[_mood()], FACE_GROW)
	queue_redraw()


func setup(row: UnitBar) -> void:
	_row = row
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var cell := PORTRAIT.get_width() / float(Face.size())
	for i: int in Face.size():
		var one := AtlasTexture.new()
		one.atlas = PORTRAIT
		one.region = Rect2(i * cell, 0, cell, PORTRAIT.get_height())
		_faces.append(one)
	row.show_face(_faces[Face.WATCH], FACE_GROW)
	row.call_it(T.t("boss.name"))
	var shells: Array = GameDB.bal("boss.shell_hp", [])
	if shells.size() == 3:
		var total := float(shells[0]) + float(shells[1]) + float(shells[2])
		if total > 0.0:
			_edges[1] = float(shells[2]) / total
			_edges[2] = (float(shells[1]) + float(shells[2])) / total
			show_hp(total, total)
	_enter_phase(1)


func show_hp(current: float, maximum: float) -> void:
	_row.set_hp(current, maximum)
	accessibility_description = T.t("boss.hud.hp", [ceili(current), roundi(maximum)])
	queue_redraw()


func _enter_phase(phase: int) -> void:
	if phase == _phase:
		return
	_phase = phase
	var i := clampi(3 - phase, 0, 2)
	_row.bar.wake(_edges[i], _edges[i + 1])


func _draw() -> void:
	var bar := _row.bar
	var ratio := bar.value / bar.max_value
	for i: int in [1, 2]:
		var p := bar.position + Vector2(bar.size.x * (1.0 - _edges[i]), bar.size.y * 0.5)
		var whole := ratio > _edges[i]
		_gem(p, Vector2(8, 14), Color("2a0c14"))
		_gem(p, Vector2(6.5, 12), GOLD if whole else Color("7d6148"))
		_gem(p, Vector2(4.4, 9), Color("8e2022") if whole else Color("2c2433"))
		if whole:
			_gem(p, Vector2(3.4, 7.5), Color("ff962d"))
			_gem(p + Vector2.UP, Vector2(1.7, 4), Color("fffada"))
	_draw_mood()


func _gem(p: Vector2, half: Vector2, tone: Color) -> void:
	var h := Vector2(half.x, 0)
	var v := Vector2(0, half.y)
	draw_colored_polygon(PackedVector2Array([p - v, p + h, p + v, p - h]), tone)


## 전투 자세 컷에서 오려 둔 얼굴 가운데 지금 상황의 표정을 골라 쓴다.
func _mood() -> Face:
	if _cycle.broken:
		return Face.BROKEN
	if _what in FIRE:
		return Face.FIRE
	if _cycle.open():
		return Face.ROAR
	return Face.SNARL if _phase > 1 else Face.WATCH


## 눈빛과 메달 아래의 단계 표지
func _draw_mood() -> void:
	var at := _row.hub()
	var k := _row.ring_px * 1.84 * FACE_GROW / 62.0
	if _cycle != null and _mood() in [Face.WATCH, Face.SNARL, Face.ROAR]:
		for side: float in [-1.0, 1.0]:
			var eye := at + Vector2(8.6 * side, -0.5) * k + Vector2(0.0, -_row.ring_px * 0.08)
			draw_texture_rect(FLARE, Rect2(eye - Vector2.ONE * 6 * k, Vector2.ONE * 12 * k), false, Color("ffc24c"))
	at += Vector2(-0.72, 0.74) * _row.ring_px
	draw_circle(at, 13.0, Color("2a0c14"), true, -1.0, true)
	draw_circle(at, 11.5, Color("d99a35"), true, -1.0, true)
	draw_circle(at, 9.5, Color("8c1524"), true, -1.0, true)
	draw_texture_rect(FLARE, Rect2(at - Vector2(9, 12), Vector2(18, 18)), false, Color(1.0, 0.45, 0.35, 0.55))
	var h := 1.5 + (_phase - 1) * 2.4
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(at.x - h - 1.5, at.y - 1.0 + side * 5.0, h * 2.0 + 3.0, 2.0), Color("fff1ab"))
	for i: int in _phase:
		draw_rect(Rect2(at.x + (i - (_phase - 1) * 0.5) * 4.6 - 1.2, at.y - 5.0, 2.4, 10.0), Color("fff1ab"))
