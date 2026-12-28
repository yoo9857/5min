## 챕터 지도: 세계 지도 그림 위에 스테이지가 작은 깃발로 꽂혀 있고, 깃발 사이는 발자국으로 이어진다. 용사 말은 고른 깃발 옆에 서 있다.
## 지도를 가리지 않게 표시는 작게: 깃발(깃대 밑동이 스테이지 자리) · 번호 · 작은 별 · 발자국. 크기 · 간격은 balance.json story.map.
## 깃발: 깬 스테이지 = 승리 깃발 + 별, 열린 스테이지 = 푸른 깃발, 닫힌 스테이지 = 바랜 깃발, boss 는 큰 깃발. 누르면 stage_picked (열린 것만).
## celebrate(깬 스테이지): CLEAR 도장 → 별이 하나씩 → 발자국이 금색으로 찍히며 용사 말이 다음 깃발로 걸어감 → 다음 깃발이 열림.
##   순서는 시간(_cele.t)으로만 정한다. 걸리는 시간은 balance.json story.*_sec.
## 그림(StoryArt, 없으면 도형): 지도 = 부르는 쪽이 준 텍스처, 깃발 flag_<open|clear|locked|boss>, 별 star_on · star_off,
##   발자국 foot_todo · foot_done (발끝이 위), 도장 seal_clear. 목록은 art/story/prompts.json (lint story-art).
class_name StageMap
extends Control

signal stage_picked(stage_id: String)
signal celebrate_finished

const FLAGS := { "open": "flag_open", "clear": "flag_clear", "locked": "flag_locked", "boss": "flag_boss" }
const TRAIL_STEPS := 24
const SHADE := Color(0.03, 0.03, 0.08)
const ART_DIM_LOCKED := 0.5
const LOCKED_TINT := Color(0.34, 0.36, 0.5)
const FLAG_COLORS := { "open": Color(0.25, 0.68, 0.95), "clear": Color(0.86, 0.2, 0.16), "locked": Color(0.5, 0.48, 0.46) }
const POLE := Color(0.36, 0.22, 0.1)
const RIM := Color(0.1, 0.07, 0.05)
const FOOT_TODO := Color(1.0, 0.97, 0.88, 0.85)
const FOOT_DONE := Color(1.0, 0.82, 0.3)
const GLOW := Color(0.55, 0.94, 1.0)
const PULSE_SEC := 1.3
const PULSE_GROW := 0.08
const STAR_GAP := 0.12
const STAMP_COLOR := Color(0.86, 0.14, 0.12)
const STAMP_FONT := 40
const STAMP_TILT := -0.22
const STAMP_FROM := 3.2
const STAMP_TEXT := "CLEAR"
const CHAPTER_STAMP_TEXT := "CHAPTER CLEAR"
const CHAPTER_STAMP_FONT := 62
const SEAL := 64.0
const HERO_BOB := 4.0
## 용사 말이 길을 걷는 빠르기 (깃발 사이 구간/초) · 아무리 멀어도 이 시간 안에 도착
const HERO_SPEED := 1.6
const HERO_MAX_SEC := 1.6
## 용사 말이 깃발을 가리지 않게 깃발 왼쪽으로 비켜 서는 거리 (깃발 너비 배수)
const HERO_ASIDE := 0.62
## 용사 그림 폭 가운데 몸이 차지하는 반쪽: 이만큼은 늘 액자 안에 선다
const HERO_BODY := 0.30
const SPARKS := 10
## 발자국 그림자 어긋남 · 막 찍힌 발자국이 커지는 정도 · 그 효과가 이어지는 구간 비율
const FOOT_SHADOW := Vector2(1.5, 3.0)
const FOOT_POP := 0.8
const FOOT_POP_SPAN := 0.14
## 깃발이 바람에 흔들리는 각도(라디안) · 깬 깃발에 붙는 도장 배지 크기(깃발 배수) · 명패 안쪽 여백 · 명패 테두리 · 보스 깃발 바닥의 붉은 기운
const SWAY := 0.05
const BADGE := 0.4
const PLAQUE_PAD := 9.0
const PLAQUE_EDGE := Color(0.93, 0.74, 0.3)
const BOSS_AURA := Color(1.0, 0.18, 0.12)
## 지도는 세로로 길다 (높이 = 너비 × 이 값, 지도 그림 1024×1536 과 같은 비율). 틀(ScrollContainer) 안에서 위아래로 넘긴다
const MAP_ASPECT := 1.5
## 고갯길은 길게 이어지는 여섯 공터 사이에 중간 지점 네 곳이 있다.
## 화면 중앙을 조금 확대해 번호와 별을 읽을 자리를 확보하고 원화와 길에 같은 변환을 적용한다.
const PASS_ZOOM := 1.26
const PASS_FLAG := 0.59
const PassArt := preload("res://game/battle/field_art.gd")
const PASS_STOPS := [PassArt.SIGN,PassArt.WALL,PassArt.REFUGE,PassArt.LAMP,PassArt.WALL,
	PassArt.REFUGE,PassArt.SIGN,PassArt.BELFRY,PassArt.LAMP,PassArt.SENTINEL]
const PASS_HERO := 0.77
## 고른 깃발 · 걷는 용사 말을 틀의 이 높이(0 위 ~ 1 아래)에 오게 따라간다, 따라가는 빠르기
const FOLLOW_AT := 0.58
const FOLLOW_SPEED := 7.0
const FOLLOW_SEC := 1.2

var chapter_open := true
## 넓은 지도에서 깃발 · 발자국 · 용사를 함께 키우는 배율 (battle_layout)
var _grow := 1.0
## 이 지도를 담은 넘김 틀 (BattlePage 가 준다)
var scroll: ScrollContainer
var _ids: Array[String] = []
var _selected := ""
var _art: Texture2D
var _snow := false
var _snow_time := 0.0
var _winter_stops: Texture2D
var _map_rect := Rect2()
var _buttons: Dictionary = {}
var _hero: HeroPreview
## 지도 그림 · 어둠 · 발자국: 움직이지 않는 겹이라 따로 두고, 보이는 모양(_ground_look)이 바뀔 때만 다시 그린다. 깃발 · 눈 · 연출은 이 위에 매 프레임
var _ground: Control
var _ground_seen: Array = []
var _plates: Dictionary[int, StyleBoxFlat] = {}
var _t := 0.0
var _cele: Dictionary = {}
var _cele_step := -1
var _message := ""
var _follow_t := 0.0
var _look: Dictionary = {}
## 구간마다 그림 속 길의 점들 (0~1, StoryArt.trails). 비어 있으면 이웃 깃발을 잇는 곡선
var _trails: Array = []
## 구간마다 화면 좌표로 촘촘히 다시 찍은 길 [{ pts, total }] (크기가 바뀌면 다시 계산)
var _paths: Array[Dictionary] = []
## 용사 말이 길 위에 있는 자리: 정수 = 그 번째 깃발, 사이 값 = 구간 위 (-1 = 아직 안 놓음 → 고른 깃발에 바로)
var _hero_at := -1.0
var _travel_speed := HERO_SPEED


func _ready() -> void:
	clip_contents = true
	_look = GameDB.bal("story.map", {})
	_ground = Control.new()
	_ground.show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	_hero = HeroPreview.new()
	_hero.z_index = -WingLight2D.BEHIND
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_size_hero()
	add_child(_hero)
	if scroll != null:
		scroll.scroll_started.connect(_let_go)
		scroll.resized.connect(_place)
	resized.connect(_place)


## 표시 크기 · 간격 (balance.json story.map)
func _px(key: String) -> float:
	return float(_look.get(key, 0.0)) * _grow


func _size_hero() -> void:
	_hero.size = Vector2.ONE * _px("hero") * (PASS_HERO if _snow else 1.0)


func enlarge(times: float) -> void:
	if is_equal_approx(_grow, times):
		return
	_grow = times
	_size_hero()
	_place()


## 그 챕터의 스테이지들을 지도에 놓는다. open 이 아니면 어둡게 + 가운데 안내 글(message)
func show_chapter(ids: Array[String], art: Texture2D, open: bool, message: String = "", trails: Array = [], snow: bool = false) -> void:
	_ids = ids
	_snow = snow
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if snow else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_winter_stops = PassArt.texture(PassArt.FROZEN) if snow and open else null
	_size_hero()
	_trails = trails if trails.size() == ids.size() - 1 else []
	_hero_at = -1.0
	_art = art
	chapter_open = open
	_message = message
	_cele = {}
	for id: String in _buttons:
		(_buttons[id] as Button).hide()
		(_buttons[id] as Button).queue_free()
	_buttons.clear()
	for id: String in ids:
		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.disabled = not open or not Profile.stage_open(id)
		hit.accessibility_name = GameDB.stage_code(id) + " " + T.data("stage", id, "name", str(GameDB.stages[id]["name"]))
		hit.pressed.connect(_pick.bind(id))
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_child(hit)
		_buttons[id] = hit
	_hero.visible = open and not ids.is_empty()
	_place()


func set_selected(id: String) -> void:
	_selected = id
	var dest := _ids.find(id)
	var distance := absf(float(dest) - _hero_at) if _hero_at >= 0.0 and dest >= 0 else 0.0
	_travel_speed = maxf(HERO_SPEED, distance / HERO_MAX_SEC)
	_follow_t = maxf(FOLLOW_SEC, distance / _travel_speed + 0.55)
	queue_redraw()


func _let_go() -> void:
	_follow_t = 0.0


func show_hero(class_id: String) -> void:
	_hero.show_hero(class_id, Profile.weapon_of(class_id))


## 방금 깬 스테이지의 연출을 시작한다 (이 챕터의 스테이지일 때만). 진행 저장은 이미 끝난 상태에서 부른다
func celebrate(stage_id: String) -> bool:
	var at := _ids.find(stage_id)
	if at < 0 or Profile.stage_stars(stage_id) <= 0:
		return false
	_cele = { "id": stage_id, "next": _ids[at + 1] if at + 1 < _ids.size() else "", "stars": Profile.stage_stars(stage_id), "t": 0.0 }
	_cele_step = -1
	return true


func is_celebrating() -> bool:
	return not _cele.is_empty()


## 연출을 끝까지 넘긴다 (누르면 건너뛰기 · 테스트)
func finish_celebration() -> void:
	if _cele.is_empty():
		return
	_cele = {}
	queue_redraw()
	celebrate_finished.emit()


## 스테이지 자리 = 깃대 밑동 (이 컨트롤 좌표): stages.csv 의 x · y (0~1) 는 지도 그림 기준
func node_at(index: int) -> Vector2:
	var stage: Dictionary = GameDB.stages.get(_ids[index], {})
	return _map_rect.position + Vector2(float(stage.get("x", 0.5)), float(stage.get("y", 0.5))) * _map_rect.size


## 그 스테이지 깃발의 크기 (너비 = 높이 — 그림이 정사각 칸에 들어 있다)
func flag_size(id: String) -> float:
	var boss := bool((GameDB.stages.get(id, {}) as Dictionary).get("boss", false))
	if _snow:
		return _px("boss_flag") * 0.7 if boss else _px("flag") * PASS_FLAG
	return _px("boss_flag") if boss else _px("flag")


## 넘김 틀이 따라가야 할 세로 위치 (용사 말이 틀의 FOLLOW_AT 높이에 오게)
func follow_target() -> float:
	if scroll == null:
		return 0.0
	return clampf(_hero.position.y + _hero.size.y - scroll.size.y * FOLLOW_AT, 0.0, maxf(0.0, size.y - scroll.size.y))


## 지금 화면에 보이는 스테이지 상태 (연출 중에는 도장이 찍히기 전 = open, 다음 스테이지는 열리기 전 = locked)
func state_of(id: String) -> String:
	if not _cele.is_empty():
		if id == _cele["id"] and float(_cele["t"]) < _phase_end(0):
			return "open"
		if id == _cele["next"] and Profile.stage_stars(id) == 0 and float(_cele["t"]) < _phase_end(2):
			return "locked"
	if Profile.stage_stars(id) > 0:
		return "clear"
	return "open" if Profile.stage_open(id) else "locked"


## 지금 그 깃발 아래에 보이는 별 수 (연출 중에는 하나씩 늘어난다)
func shown_stars(id: String) -> int:
	if not _cele.is_empty() and id == _cele["id"]:
		if float(_cele["t"]) < _phase_end(0):
			return 0
		return mini(int(_cele["stars"]), int(_phase_k(1) * int(_cele["stars"]) + 0.001))
	return Profile.stage_stars(id)


## 연출 단계가 끝나는 시각: 0 도장 · 1 별 · 2 걷기 · 3 열림 · 4 머무름
func _phase_end(phase: int) -> float:
	var has_next := str(_cele.get("next", "")) != ""
	var spans: Array[float] = [float(GameDB.bal("story.stamp_sec", 0.5)), float(GameDB.bal("story.star_sec", 0.3)) * int(_cele.get("stars", 1)),
			float(GameDB.bal("story.walk_sec", 1.2)) if has_next else 0.0, float(GameDB.bal("story.unlock_sec", 0.7)),
			float(GameDB.bal("story.hold_sec", 0.6))]
	var total := 0.0
	for i: int in mini(phase, spans.size() - 1) + 1:
		total += spans[i]
	return total


## 단계 안에서의 진행 0~1
func _phase_k(phase: int) -> float:
	var from := _phase_end(phase - 1) if phase > 0 else 0.0
	var to := _phase_end(phase)
	return clampf((float(_cele["t"]) - from) / maxf(0.001, to - from), 0.0, 1.0)


func _pick(id: String) -> void:
	if is_celebrating():
		finish_celebration()
		if not _buttons.has(id):
			return
	Sfx.play("click")
	stage_picked.emit(id)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and is_celebrating():
		finish_celebration()


## 틀이 지도보다 길면 (가로 화면 · 긴 폰) 지도를 키워 틀을 채운다
func _place() -> void:
	var width := size.x * (PASS_ZOOM if _snow else 1.0)
	if scroll != null:
		width = maxf(width, scroll.size.y / MAP_ASPECT)
	custom_minimum_size.y = width * MAP_ASPECT
	_map_rect = Rect2((size.x - width) * 0.5, 0, width, size.y)
	for i: int in _ids.size():
		var hit: Button = _buttons.get(_ids[i])
		if hit != null:
			var side := flag_size(_ids[i])
			hit.position = node_at(i) + Vector2(-side * 0.5, -side)
			hit.size = Vector2(side, side + _px("label_font") + _px("star"))
	_build_paths()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t = fmod(_t + delta, PULSE_SEC * 4.0)
	if _snow:
		_snow_time += delta
	if not _cele.is_empty():
		_cele["t"] = float(_cele["t"]) + delta
		_run_cues()
		if float(_cele["t"]) >= _phase_end(4):
			finish_celebration()
	_place_hero(delta)
	_refresh_ground()
	if scroll != null and (_follow_t > 0.0 or not _cele.is_empty()):
		_follow_t = maxf(0.0, _follow_t - delta)
		scroll.scroll_vertical = int(lerpf(float(scroll.scroll_vertical), follow_target(), minf(1.0, FOLLOW_SPEED * delta)))
	queue_redraw()


## 연출의 소리: 도장이 찍힐 때 · 별마다 · 다음 깃발이 열릴 때 한 번씩
func _run_cues() -> void:
	var t := float(_cele["t"])
	var star_sec := float(GameDB.bal("story.star_sec", 0.3))
	var cues: Array[Array] = [[_phase_end(0) * 0.6, "build"]]
	for i: int in int(_cele["stars"]):
		cues.append([_phase_end(0) + star_sec * (i + 0.5), "crit"])
	cues.append([_phase_end(2), "supply" if str(_cele["next"]) != "" else "win"])
	while _cele_step + 1 < cues.size() and t >= float(cues[_cele_step + 1][0]):
		_cele_step += 1
		Sfx.play(str(cues[_cele_step][1]))


## 구간의 길을 화면 좌표로 촘촘히: 그림에서 찾은 길이 있으면 그 점들, 없으면 이웃 깃발을 지나는 곡선
func _build_paths() -> void:
	_paths.clear()
	for index: int in range(_ids.size() - 1):
		var pts := PackedVector2Array()
		if index < _trails.size() and (_trails[index] as Array).size() >= 2:
			for p: Variant in _trails[index]:
				pts.append(_map_rect.position + Vector2(float(p[0]), float(p[1])) * _map_rect.size)
			pts[0] = node_at(index)
			pts[pts.size() - 1] = node_at(index + 1)
		else:
			var a := node_at(index)
			var b := node_at(index + 1)
			var before := node_at(index - 1) if index > 0 else a - (b - a)
			var after := node_at(index + 2) if index + 2 < _ids.size() else b + (b - a)
			for s: int in TRAIL_STEPS + 1:
				pts.append(a.cubic_interpolate(b, before, after, float(s) / TRAIL_STEPS))
		var total := 0.0
		for s: int in range(1, pts.size()):
			total += pts[s - 1].distance_to(pts[s])
		_paths.append({ "pts": pts, "total": total })


## 길 위 k 지점의 자리와 진행 방향 { at, dir }
func _along(index: int, k: float) -> Dictionary:
	if index < 0 or index >= _paths.size():
		return { "at": node_at(clampi(index, 0, _ids.size() - 1)), "dir": Vector2.UP }
	var pts: PackedVector2Array = _paths[index]["pts"]
	var want := clampf(k, 0.0, 1.0) * float(_paths[index]["total"])
	var walked := 0.0
	for s: int in range(1, pts.size()):
		var length := pts[s - 1].distance_to(pts[s])
		if walked + length >= want and length > 0.0:
			return { "at": pts[s - 1].lerp(pts[s], (want - walked) / length), "dir": (pts[s] - pts[s - 1]) / length }
		walked += length
	return { "at": pts[pts.size() - 1], "dir": Vector2.UP }


## 두 스테이지 사이에 찍을 발자국들 [{ at, turn, k }]: 길을 따라 foot_gap 마다, 왼발 · 오른발을 번갈아 옆으로, 깃발 둘레는 비운다
func footprints(index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if index >= _paths.size():
		return out
	var total := float(_paths[index]["total"])
	var gap := maxf(4.0, _px("foot_gap"))
	var skip := _px("flag") * 0.2
	var at := skip
	while at < total - skip:
		var spot := _along(index, at / maxf(1.0, total))
		var dir: Vector2 = spot["dir"]
		var side := Vector2(-dir.y, dir.x) * _px("foot_side") * (1.0 if out.size() % 2 == 0 else -1.0)
		out.append({ "at": spot["at"] + side, "turn": dir.angle() + PI * 0.5, "k": at / maxf(1.0, total) })
		at += gap
	return out


## 그 구간의 발자국이 금색으로 찍힌 비율 (깬 구간 1, 연출 중인 구간은 걷는 만큼)
func trail_fill(index: int) -> float:
	if not _cele.is_empty() and _ids[index] == _cele["id"]:
		return 0.0 if float(_cele["t"]) < _phase_end(1) else _phase_k(2)
	return 1.0 if Profile.stage_stars(_ids[index]) > 0 else 0.0


## 용사 말: 고른 깃발까지 길을 따라 걸어간다 (연출 중에는 깬 깃발 → 다음 깃발). 걷는 동안은 통통 뛰고 가는 쪽을 본다
func _place_hero(delta: float) -> void:
	if not _hero.visible:
		return
	var target := float(maxi(0, _ids.find(_selected)))
	if not _cele.is_empty():
		var from := _ids.find(str(_cele["id"]))
		var walking := str(_cele["next"]) != "" and float(_cele["t"]) >= _phase_end(1)
		_hero_at = float(from) + (smoothstep(0.0, 1.0, _phase_k(2)) if walking else 0.0)
	elif _hero_at < 0.0:
		_hero_at = target
	else:
		_hero_at = move_toward(_hero_at, target, _travel_speed * delta)
	var index := clampi(int(floor(_hero_at)), 0, maxi(0, _ids.size() - 2))
	var k := _hero_at - float(index)
	var spot := _along(index, k) if _ids.size() > 1 else { "at": node_at(0), "dir": Vector2.UP }
	var moving := (not _cele.is_empty() and k > 0.001 and k < 0.999) or (_cele.is_empty() and not is_equal_approx(_hero_at, target))
	var near_flag := minf(k, 1.0 - k) * 2.0
	var aside := Vector2(-_px("flag") * (PASS_FLAG if _snow else 1.0) * HERO_ASIDE * (1.0 - clampf(near_flag * 3.0, 0.0, 1.0)), 0.0)
	if _snow:
		var stop := roundi(_hero_at)
		aside.x *= -1.08 if stop in [0,4,8] else 1.13
	var lift := HERO_BOB * sin(TAU * _t / PULSE_SEC)
	var dir := Vector2.ZERO
	if moving:
		lift = 0.0
		dir = spot["dir"]
		if _cele.is_empty() and target < _hero_at:
			dir = -dir
	_hero.travel(dir)
	var foot := (spot["at"] as Vector2) + aside
	var body := _hero.size.x * HERO_BODY
	foot.x = clampf(foot.x, body, maxf(body, size.x - body))
	_hero.position = foot + Vector2(-_hero.size.x * 0.5, -_hero.size.y + lift)


func _refresh_ground() -> void:
	var now := _ground_look()
	if now != _ground_seen:
		_ground_seen = now
		_ground.queue_redraw()


## 바닥 겹의 모양을 정하는 모든 것: 그림 · 자리 · 구간마다 걸은 비율
func _ground_look() -> Array:
	var look: Array = [_art, _map_rect, size, chapter_open, _snow, _grow, _ids]
	for i: int in range(_ids.size() - 1):
		look.append(trail_fill(i))
	return look


func _draw_ground() -> void:
	_ground.draw_rect(Rect2(Vector2.ZERO, size), SHADE)
	if _art != null:
		_ground.draw_texture_rect(_art, _map_rect, false, Color.WHITE if chapter_open else LOCKED_TINT)
	_ground.draw_rect(Rect2(Vector2.ZERO, size), Color(SHADE, float(_look.get("art_dim", 0.0)) if chapter_open else ART_DIM_LOCKED))
	if chapter_open:
		for i: int in range(_ids.size() - 1):
			_draw_trail(i)


func _draw() -> void:
	if not chapter_open or _ids.is_empty():
		var font := get_theme_default_font()
		var width := font.get_string_size(_message, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.HEADING_SIZE).x
		var px := clampi(floori(UiTheme.HEADING_SIZE * (size.x - 36.0) / maxf(width, 1.0)), 14, UiTheme.HEADING_SIZE)
		width = font.get_string_size(_message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2((size.x - width) * 0.5, _view_middle())
		draw_string_outline(font, at, _message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, SHADE)
		draw_string(font, at, _message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiTheme.TEXT)
		return
	for i: int in _ids.size():
		_draw_flag(i)
	if _snow:
		_draw_snow()
	_draw_celebration()


## 지도 그림 위의 눈발은 두 속도로 흐른다. 스크롤 밖에서는 그리지 않는다.
func _draw_snow() -> void:
	var top := float(scroll.scroll_vertical) if scroll != null else 0.0
	var bottom := top + (scroll.size.y if scroll != null else size.y)
	for i: int in 88:
		var far := i % 3 != 0
		var age := fposmod(_snow_time * (0.117 if far else 0.18) + i*0.618,1.0)
		var y := size.y * age
		if y < top or y > bottom:
			continue
		var x := fposmod(i*79.91-_snow_time*(30.0 if far else 55.0)+sin(_snow_time*1.7+i)*6.0,maxf(1.0,size.x))
		draw_circle(Vector2(x,y),1.13 if far else 1.88,Color(0.87,0.96,1.0,0.51+0.24*sin(_snow_time*2.6+i)),true,-1,true)


## 지금 틀에 보이는 부분의 가운데 높이 (이 컨트롤 좌표)
func _view_middle() -> float:
	if scroll == null:
		return size.y * 0.5
	return float(scroll.scroll_vertical) + scroll.size.y * 0.5


## 길 한 구간의 발자국: 지나온 만큼 금색 발자국, 나머지는 흰 발자국. 지도 위에서 또렷하게 어두운 그림자를 깔고, 막 찍힌 것은 크게 찍혔다 줄어든다
func _draw_trail(index: int) -> void:
	var fill := trail_fill(index)
	var todo := StoryArt.tex("foot_todo")
	var done := StoryArt.tex("foot_done")
	var foot := _px("foot") * (0.68 if _snow else 1.0)
	for step: Dictionary in footprints(index):
		var walked := fill > 0.0 and float(step["k"]) <= fill
		var fresh := clampf(1.0 - (fill - float(step["k"])) / FOOT_POP_SPAN, 0.0, 1.0) if walked and fill < 1.0 else 0.0
		var side := foot * (1.0 + FOOT_POP * fresh)
		var art := done if walked else todo
		if art != null:
			_ground.draw_set_transform(Vector2(step["at"]) + FOOT_SHADOW, float(step["turn"]))
			_ground.draw_texture_rect(art, Rect2(Vector2(-side, -side) * 0.56, Vector2(side, side) * 1.12), false, Color(0, 0, 0, 0.55))
			_ground.draw_set_transform(step["at"], float(step["turn"]))
			var tint := Color("b4eeff") if _snow and not walked else Color.WHITE
			_ground.draw_texture_rect(art, Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), false, tint)
		else:
			_ground.draw_set_transform(step["at"], float(step["turn"]), Vector2(0.55, 1.0))
			_ground.draw_circle(Vector2.ZERO, side * 0.5, RIM)
			_ground.draw_circle(Vector2.ZERO, side * 0.5 - 2.0, FOOT_DONE if walked else FOOT_TODO)
	_ground.draw_set_transform(Vector2.ZERO)


## 깃발 하나: 땅 그림자 · (고른 것이면) 빛 고리 · 깃발 · 번호 · 별
func _draw_flag(index: int) -> void:
	var id := _ids[index]
	var base := node_at(index)
	var state := state_of(id)
	var boss := GameDB.has_boss(id)
	var picked := id == _selected
	var pulse := 0.5 - 0.5 * cos(TAU * _t / PULSE_SEC)
	var side := flag_size(id) * (1.0 + (PULSE_GROW * pulse if picked else 0.0))
	draw_set_transform(base, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, side * 0.26, Color(0, 0, 0, 0.4))
	if picked:
		draw_circle(Vector2.ZERO, side * 0.44, Color(GLOW, 0.22 + 0.25 * pulse))
		draw_arc(Vector2.ZERO, side * 0.4, 0.0, TAU, 40, Color(GLOW, 0.95), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	if boss and state != "clear":
		draw_set_transform(base, 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, side * (0.5 + 0.08 * pulse), Color(BOSS_AURA, 0.22 + 0.18 * pulse))
		draw_set_transform(Vector2.ZERO)
	var flag_name: String = FLAGS["boss" if boss and state != "clear" else state]
	var art := StoryArt.tex(flag_name)
	var sway := SWAY * sin(TAU * _t / PULSE_SEC + index) * (1.0 if picked else 0.35) if state != "locked" else 0.0
	draw_set_transform(base, sway)
	if _winter_stops != null and index < PASS_STOPS.size():
		var region: Rect2 = PassArt.REGIONS[PASS_STOPS[index]]
		var span := region.size * (side * 0.93 / maxf(region.size.x,region.size.y))
		var dest := Rect2(Vector2(-0.5*span.x,-span.y+1.0),span)
		var tint := Color("b1c4df") if state == "locked" else Color.WHITE
		draw_texture_rect_region(_winter_stops,Rect2(dest.position+Vector2(1.5,2.5),span),region,Color(0.04,0.07,0.16,0.72))
		draw_texture_rect_region(_winter_stops,dest,region,tint)
		if state == "locked":
			_draw_pass_lock(Vector2(span.x*0.32,-9.0))
	elif art != null:
		var tint := LOCKED_TINT.lightened(0.35) if boss and state == "locked" else Color.WHITE
		draw_texture_rect(art, Rect2(Vector2(-side * 0.5, -side), Vector2(side, side)), false, tint)
	else:
		_draw_plain_flag(Vector2.ZERO, side, state, boss)
	var seal := StoryArt.tex("seal_clear")
	if seal != null and state == "clear":
		var badge := side * BADGE
		draw_texture_rect(seal, Rect2(Vector2(side * 0.14, -side * 0.98), Vector2(badge, badge)), false)
	draw_set_transform(Vector2.ZERO)
	_draw_plaque(base, id, state, picked)


func _draw_pass_lock(at: Vector2) -> void:
	draw_circle(at,10.5,Color("111c33"),true,-1,true)
	draw_arc(at+Vector2.UP*2.0,3.55,PI,TAU,12,Color("f4db9e"),1.85,true)
	draw_rect(Rect2(at-Vector2(5.1,2.1),Vector2(10.2,7.5)),Color("f4db9e"))
	draw_circle(at+Vector2.DOWN*1.3,1.36,Color("141a2c"),true,-1,true)


## 깃발 아래 명패: 어두운 알약 판 + 금테 안에 번호, 그 아래 별 (깬 스테이지만)
func _draw_plaque(base: Vector2, id: String, state: String, picked: bool) -> void:
	var font := get_theme_default_font()
	var font_size := int(_px("label_font"))
	var code := GameDB.stage_code(id)
	var text := font.get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var plate := Rect2(base + Vector2(-text.x * 0.5 - PLAQUE_PAD, 5.0), Vector2(text.x + PLAQUE_PAD * 2.0, font_size + 4.0))
	draw_style_box(_plate(GLOW if picked else (PLAQUE_EDGE if state != "locked" else Color(PLAQUE_EDGE, 0.35)), int(plate.size.y * 0.5)), plate)
	draw_string(font, plate.position + Vector2(PLAQUE_PAD, font_size * 0.86), code, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			UiTheme.TEXT if state != "locked" else UiTheme.TEXT_DIM)
	var stars := shown_stars(id)
	if state != "clear" and stars <= 0:
		return
	var star := _px("star")
	var total := star * 3.0 + star * STAR_GAP * 2.0
	for s: int in 3:
		var star_at := Vector2(base.x - total * 0.5 + star * 0.5 + s * star * (1.0 + STAR_GAP), plate.end.y + star * 0.62)
		var star_art := StoryArt.tex("star_on" if s < stars else "star_off")
		if star_art != null:
			draw_texture_rect(star_art, Rect2(star_at - Vector2(star, star) * StarRow.ART_GROW * 0.5, Vector2(star, star) * StarRow.ART_GROW), false)
			continue
		var shape := StarRow.star_points(star_at, star * 0.5)
		draw_colored_polygon(shape, UiTheme.GOLD if s < stars else StarRow.EMPTY)
		shape.append(shape[0])
		draw_polyline(shape, StarRow.EDGE, 1.5, true)


## 명패 판: 테 색 · 둥글기마다 하나를 만들어 다시 쓴다
func _plate(edge: Color, radius: int) -> StyleBoxFlat:
	var key := hash([edge, radius])
	if not _plates.has(key):
		var box := StyleBoxFlat.new()
		box.bg_color = Color(SHADE, 0.82)
		box.border_color = edge
		box.set_border_width_all(2)
		box.set_corner_radius_all(radius)
		_plates[key] = box
	return _plates[key]


## 그림이 없을 때의 깃발: 깃대 + 세모 깃 (상태 색, 보스는 검붉게)
func _draw_plain_flag(base: Vector2, side: float, state: String, boss: bool) -> void:
	var top := base + Vector2(0, -side * 0.92)
	draw_line(base, top, RIM, 7.0, true)
	draw_line(base, top, POLE, 3.0, true)
	var cloth: Color = Color(0.45, 0.06, 0.1) if boss and state != "clear" else FLAG_COLORS.get(state, FLAG_COLORS["locked"])
	if boss and state == "locked":
		cloth = cloth.darkened(0.35)
	var shape := PackedVector2Array([top, top + Vector2(side * 0.52, side * 0.17), top + Vector2(0, side * 0.36)])
	draw_colored_polygon(shape, cloth)
	shape.append(shape[0])
	draw_polyline(shape, RIM, 2.5, true)
	draw_circle(top, 4.5, UiTheme.GOLD if state == "clear" else RIM)


## 연출 덧그림: 도장(크게 → 제자리로 쾅) · 별이 터질 때 반짝임 · 다음 깃발이 열릴 때 퍼지는 고리 · 챕터를 다 깼으면 큰 도장
func _draw_celebration() -> void:
	if _cele.is_empty():
		return
	var t := float(_cele["t"])
	var from := _ids.find(str(_cele["id"]))
	var side := flag_size(_ids[from])
	var centre := node_at(from) + Vector2(0, -side * 0.5)
	var k := _phase_k(0)
	var land := minf(1.0, k / 0.6)
	_draw_stamp(centre + Vector2(side * 0.55, -side * 0.62), STAMP_TEXT, STAMP_FONT, lerpf(STAMP_FROM, 1.0, land * land), minf(1.0, k * 3.0))
	if k >= 0.6 and t < _phase_end(1):
		_draw_sparks(centre, side * 0.5 + 60.0 * clampf((t - _phase_end(0) * 0.6) / 0.5, 0.0, 1.0), UiTheme.GOLD)
	var next := str(_cele["next"])
	if next != "" and t >= _phase_end(2):
		var grow := _phase_k(3)
		var spot := node_at(from + 1) + Vector2(0, -flag_size(next) * 0.5)
		draw_arc(spot, flag_size(next) * 0.5 + 80.0 * grow, 0.0, TAU, 48, Color(GLOW, 1.0 - grow), 8.0 * (1.0 - grow) + 1.0, true)
		_draw_sparks(spot, flag_size(next) * 0.5 + 50.0 * grow, Color(GLOW, 1.0 - grow))
	if next == "" and t >= _phase_end(1):
		var big := _phase_k(3)
		var width := get_theme_default_font().get_string_size(CHAPTER_STAMP_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, CHAPTER_STAMP_FONT).x
		var px := clampi(floori(CHAPTER_STAMP_FONT * (size.x - SEAL * 2) / maxf(width, 1.0)), 18, CHAPTER_STAMP_FONT)
		_draw_stamp(Vector2(size.x * 0.5, _view_middle()), CHAPTER_STAMP_TEXT, px, lerpf(STAMP_FROM, 1.0, minf(1.0, big * 2.0)), minf(1.0, big * 3.0))


## 도장: 글자 판 + (그림이 있으면) 왼쪽에 밀랍 도장
func _draw_stamp(at: Vector2, text: String, font_size: int, grow: float, alpha: float) -> void:
	var font := get_theme_default_font()
	var box := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pad := Vector2(16, 6)
	draw_set_transform(at, STAMP_TILT, Vector2(grow, grow))
	var rect := Rect2(-box * 0.5 - pad, box + pad * 2.0)
	draw_rect(rect, Color(1.0, 0.96, 0.9, 0.92 * alpha))
	draw_rect(rect, Color(STAMP_COLOR, alpha), false, 5.0)
	draw_rect(rect.grow(-6.0), Color(STAMP_COLOR, alpha), false, 2.0)
	draw_string(font, Vector2(-box.x * 0.5, box.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(STAMP_COLOR, alpha))
	var seal := StoryArt.tex("seal_clear")
	if seal != null:
		draw_texture_rect(seal, Rect2(Vector2(rect.position.x - SEAL * 0.7, -SEAL * 0.5), Vector2(SEAL, SEAL)), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_sparks(centre: Vector2, reach: float, color: Color) -> void:
	for i: int in SPARKS:
		var dir := Vector2.RIGHT.rotated(TAU * i / SPARKS + 0.3)
		draw_line(centre + dir * reach * 0.72, centre + dir * reach, color, 4.0, true)
