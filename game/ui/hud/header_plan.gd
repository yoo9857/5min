## 전투 머리줄의 자리표 (docs/HUD_LAYOUT.md 「머리줄」): 가로 · 세로 · 레이드가 한 규칙을 쓴다. 시계가 축이고, 왼쪽(지킬 것)과 오른쪽(막을 것)은 폭 · 높이 · 거리가 같다.
##   첫 줄 = 수호석 날개 | 시계 | 다음 적 (보스가 나오면 보스) 날개
##   둘째 줄 (보스가 있을 때) = 약점 | 안내 띠 | 다음 적. 세로는 두 쪽지가 나란히 서고 안내 띠가 그 아래로 간다
##   미니맵은 왼쪽, 단추는 오른쪽. 치수는 HUD 안의 좌표 (hud_frame.gd 의 zoom 전)
extends RefCounted

const Frame := preload("res://game/ui/hud/hud_frame.gd")
## 시계: 축에서 잰 네모 · 글자 크기
const CLOCK: Array[Rect2] = [Rect2(-82, 10, 164, 76), Rect2(-63, 10, 126, 68)]
const CLOCK_RAID := Rect2(-78, 5, 156, 72)
const CLOCK_FONT: Array[int] = [40, 35]
## 날개: (위, 막대 판의 높이) · 얼굴 자리의 바깥 반지름 · 가장 긴 폭 · 이름 줄의 글자
const WING: Array[Vector2] = [Vector2(21, 54), Vector2(18, 52)]
const WING_RAID := Vector2(15, 50)
const RING: Array[float] = [44.0, 38.0]
const RING_RAID := 37.0
const WING_MOST := 392.0
const WING_MOST_RAID := 480.0
const NAME: Array[float] = [16.5, 15.0]
const EDGE: Array[float] = [20.0, 7.0]
## 쪽지: (폭, 높이) · 위 · 사이 · 가로에서 두 쪽지 사이의 안내 띠 자리 · 글자
const TAG: Array[Vector2] = [Vector2(176, 38), Vector2(172, 36)]
const TAG_TOP: Array[float] = [106.0, 92.0]
const GAP := 9.0
const BAND := 264.0
const TAG_FONT: Array[int] = [16, 15]
## 안내 띠: 가장 넓은 폭 · 쪽지가 없을 때의 위
const BAND_MOST: Array[float] = [540.0, 432.0]
const BAND_LEAST: Array[float] = [264.0, 352.0]
const BAND_TOP: Array[float] = [100.0, 92.0]
## 단추: 손가락에 맞는 가장 짧은 변(화면 px) · 크기 · 사이
const KEY_TOUCH := 78.0
const KEY: Array[float] = [56.0, 60.0]
const KEY_GAP: Array[float] = [10.0, 8.0]
const KEY_TOP: Array[float] = [18.0, 94.0]
## 미니맵 그림의 왼쪽 위 (테는 둘레로 FRAME 만큼) · 세로 폭에 대한 가로 폭
const MAP_AT: Array[Vector2] = [Vector2(26, 24), Vector2(18, 101)]
const MAP_WIDE := 1.3
const FRAME := 6.0
const MAP_GAP := 18.0
## 첫 줄이 끝나는 곳
const BOTTOM: Array[float] = [92.0, 84.0]
const BOTTOM_RAID: Array[float] = [93.0, 174.0]
## 레이드의 패턴 판: 축에서 잰 네모 (양끝의 둥근 자리는 위아래로 조금 나온다)
const CUE: Array[Rect2] = [Rect2(-200, 82, 400, 58), Rect2(-212, 100, 424, 62)]

var wide := false
var _h: HudHeader


func _init(header: HudHeader) -> void:
	_h = header


func _at() -> int:
	return 0 if wide else 1


func axis() -> float:
	return _h.home.size.x * 0.5


func arrange() -> void:
	var i := _at()
	var raid := _h.is_raid()
	var width := _h.home.size.x
	if width <= 0.0:
		return
	var mid := axis()
	_seat_keys(width)
	var clock := CLOCK_RAID if raid and wide else CLOCK[i]
	_put(_h.time_plate, Rect2(Vector2(mid + clock.position.x, clock.position.y), clock.size))
	_h.time_plate.font_px = CLOCK_FONT[i]
	var row := WING_RAID if raid and wide else WING[i]
	var wing := _wing(width, clock.size.x * 0.5, raid)
	var left := Rect2(mid - clock.size.x * 0.5 - wing, row.x, wing, row.y)
	var right := Rect2(mid + clock.size.x * 0.5, row.x, wing, row.y)
	for unit: HudHeader.UnitBar in [_h.circle_row, _h.boss_row, _h.next_row]:
		unit.ring_px = RING_RAID if raid else RING[i]
		unit.font_px = NAME[i]
		_put(unit, left if unit == _h.circle_row else right)
		unit.arrange()
	if raid:
		_h.bottom = BOTTOM_RAID[i]
		_put(_h.cue, Rect2(CUE[i].position + Vector2(mid, 0.0), CUE[i].size))
		return
	_h.bottom = BOTTOM[i]
	var tag := TAG[i]
	var apart := BAND * 0.5 + GAP if wide else GAP * 0.5
	_h.weak_tag.font_px = TAG_FONT[i]
	_h.next_tag.font_px = TAG_FONT[i]
	_put(_h.weak_tag, Rect2(mid - apart - tag.x, TAG_TOP[i], tag.x, tag.y))
	_put(_h.next_tag, Rect2(mid + apart, TAG_TOP[i], tag.x, tag.y))


## 날개의 폭: 좌우가 늘 같다. 가로는 미니맵과 단추 가운데 더 좁은 쪽에 맞춘다
func _wing(width: float, clock: float, raid: bool) -> float:
	if not wide:
		return width * 0.5 - clock - EDGE[1]
	var from := MAP_AT[0].x + map_width() + FRAME + MAP_GAP
	var upto := width
	for key: Control in _h.keys():
		upto = minf(upto, key.position.x)
	return minf(minf(axis() - from, upto - MAP_GAP - axis()) - clock, WING_MOST_RAID if raid else WING_MOST)


## 가로 = 오른쪽 위에 한 줄 (속도 · 전투 정보 · 일시정지), 세로 = 오른쪽에 위에서 아래로 (일시정지 · 전투 정보 · 속도)
func _seat_keys(width: float) -> void:
	var i := _at()
	var px := maxf(KEY[0], ceilf(KEY_TOUCH / Frame.zoom_of(_h.home))) if wide else KEY[1]
	var step := px + KEY_GAP[i]
	var n := 0
	for key: Control in _h.keys():
		var at := Vector2(width - EDGE[0] - px - step * n, KEY_TOP[0]) if wide else Vector2(width - EDGE[1] - 2.0 - px, KEY_TOP[1] + step * n)
		_put(key, Rect2(at, Vector2.ONE * px))
		n += 1


static func _put(part: Control, at: Rect2) -> void:
	part.position = at.position
	part.size = at.size


func map_width() -> float:
	return float(GameDB.bal("ui.minimap_width", 108.0)) * (MAP_WIDE if wide else 1.0)


## 미니맵 그림의 네모. 펼치면 머리줄 아래에서 커진다
func map_rect(shape: float, big: bool) -> Rect2:
	var at := MAP_AT[_at()]
	var width := map_width()
	if big:
		width = float(GameDB.bal("ui.minimap_width", 108.0)) * float(GameDB.bal("ui.minimap_zoom", 2.9))
		at.y = (_h.bottom if wide else _h.floor_y()) + FRAME + 8.0
	return Rect2(at, Vector2(width, width * shape))


## 단추와 미니맵까지 포함해 머리줄이 끝나는 곳 (세로의 관문 표시는 이 아래에)
func sides_end() -> float:
	var end := _h.floor_y()
	for key: Control in _h.keys():
		end = maxf(end, key.position.y + key.size.y)
	return maxf(end, _h.minimap.get_rect().end.y + FRAME) if _h.minimap != null else end


## 안내 띠의 자리. need = 글이 바라는 폭, tall = 띠의 높이
func band_rect(need: float, tall: float) -> Rect2:
	var i := _at()
	var from := MAP_AT[i].x if wide else EDGE[1]
	var upto := _h.home.size.x - from
	var most := BAND_MOST[i]
	var top := BAND_TOP[i]
	if _h.is_raid() and wide:
		## 용의 얼굴을 가리지 않게 패턴 판의 왼쪽 옆으로
		var right := axis() + CUE[0].position.x - GAP
		var room := minf(clampf(need, BAND_LEAST[0], BAND_MOST[0]), right - from - map_width() - MAP_GAP)
		return Rect2(right - room, CUE[0].position.y, room, tall)
	if _h.is_raid():
		top = _h.bottom + 8.0
	elif _h.tags_shown():
		if wide and need <= BAND:
			most = BAND
		else:
			top = TAG_TOP[i] + TAG[i].y + GAP
	if _h.is_minimap_big():
		from = _h.minimap.get_rect().end.x + MAP_GAP
		if not wide:
			upto = _h.keys()[0].position.x - GAP
	var width := minf(clampf(need, minf(BAND_LEAST[i], most), most), upto - from)
	var mid := clampf(axis(), from + width * 0.5, maxf(from + width * 0.5, upto - width * 0.5))
	return Rect2(mid - width * 0.5, top, width, tall)
