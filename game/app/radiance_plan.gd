## 신의 축복 화면의 자리 (그리지 않는다). 가로 = 왼쪽에 축복 고르기 · 가운데 용사 · 오른쪽에 단계 판, 세로 = 위에 무대 · 축복 한 줄 · 아래에 단계 판.
## 축복이 일곱 개로 늘어도 겹치지 않는다 (시험: lobby.test_radiance_plan)
extends RefCounted

const PAD := 36.0
## 용사의 칸 한 변이 이 크기일 때를 1 로 본다 (불꽃 · 문장 · 슬라임의 크기가 따라온다)
const UNIT := 276.0

var wide := true
var title := Rect2()
var close := Rect2()
## 재화 판의 오른쪽 끝 · 세로 가운데
var purse := Vector2.ZERO
var cells: Array[Rect2] = []
var panel := Rect2()
## 잿불룡으로 가는 줄
var gate := Rect2()
var hero := Rect2()
## 용사의 발밑
var foot := Vector2.ZERO
var plaque := Rect2()


## safe = 노치를 피한 여백 (왼쪽 · 위 · 오른쪽 · 아래), count = 축복의 수
func _init(room: Vector2, p_wide: bool, count: int, safe := Vector4.ZERO) -> void:
	wide = p_wide
	var area := Rect2(safe.x, safe.y, room.x - safe.x - safe.z, room.y - safe.y - safe.w)
	if wide:
		_across(area, maxi(1, count))
	else:
		_down(area, maxi(1, count))
	hero = Rect2(foot + Vector2(-0.5, -0.98) * hero.size.x, hero.size)


func _across(area: Rect2, count: int) -> void:
	var low := area.end.y - 30.0
	title = Rect2(area.position + Vector2(PAD, 18), Vector2(460, 80))
	close = Rect2(area.end.x - PAD - 72.0, area.position.y + 20.0, 72, 72)
	purse = Vector2(close.position.x - 20.0, close.get_center().y)
	var thick := clampf(area.size.x * 0.33, 460.0, 600.0)
	panel = Rect2(area.end.x - PAD - thick, area.position.y + 108.0, thick, low - area.position.y - 108.0)
	var side := clampf(area.size.x * 0.195, 250.0, 352.0)
	gate = Rect2(area.position.x + PAD, low - 84.0, side, 84)
	var top := area.position.y + 136.0
	var step := minf(142.0, (gate.position.y - 22.0 - top) / count)
	for i: int in count:
		cells.append(Rect2(area.position.x + PAD, top + i * step, side, step - 8.0))
	var open := panel.position.x - gate.end.x
	foot = Vector2(gate.end.x + open * 0.5, area.position.y + area.size.y * 0.79)
	hero.size = Vector2.ONE * minf(minf(410.0, open * 0.49), area.size.y * 0.42)
	var span := minf(430.0, open - 8.0)
	plaque = Rect2(foot.x - span * 0.5, minf(foot.y + 74.0, low - 62.0), span, 62)


func _down(area: Rect2, count: int) -> void:
	title = Rect2(area.position + Vector2(18, 8), Vector2(area.size.x - 110.0, 74))
	close = Rect2(area.end.x - 80.0, area.position.y + 12.0, 66, 66)
	purse = Vector2(area.end.x - 16.0, area.position.y + 114.0)
	gate = Rect2(area.position.x + 14.0, area.end.y - 74.0, area.size.x - 28.0, 62)
	panel = Rect2(area.position.x + 8.0, gate.position.y - 6.0 - 452.0, area.size.x - 16.0, 452)
	var step := minf(168.0, (area.size.x - 24.0) / count)
	var from := area.get_center().x - step * count * 0.5
	for i: int in count:
		cells.append(Rect2(from + i * step, panel.position.y - 124.0, step, 122))
	var open := cells[0].position.y - area.position.y - 84.0
	foot = Vector2(area.get_center().x, cells[0].position.y - 84.0)
	hero.size = Vector2.ONE * clampf(open * 0.62, 120.0, 340.0)
	plaque = Rect2(foot.x - 180.0, foot.y + 24.0, 360, 50)
