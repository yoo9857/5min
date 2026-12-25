## 도면 위의 조립 (가로 타워 책의 왼쪽 장, tower_draft). 부품을 고르면 그 이음새가 벌어지고 새 부품이 기중기에 잉크 그림으로 매달린다 (hang).
## 들린 것은 하나로 이어진 사슬이다: 도르래 → 밧줄 → 갈고리 → 무기 → 몸체와 룬. 무기 · 룬의 자리는 몸체에서 잰 값(_apart)이라 몸체가 가면 같이 가고, 흔들림도 한 덩어리로 받는다.
## 끼우면 밧줄을 따라 내려와 맞물리고, 닿은 순간부터 물감이 차오른다 (swap · show_parts). drafted 가 꺼져 있으면 (세로 화면) 원래 조립 연출 그대로.
extends TowerAssembly

## 통째로 짓기가 끝났다 (추천 장착 · 조합 장착 · 특별 1/2/3)
signal built

const INK := preload("res://game/ui/draft_ink.gdshader")
const LateArt := preload("res://game/ui/late_art.gd")
const Dust := preload("res://game/ui/tower_dust.gd")
const FIBRE := preload("res://art/collection/album/fibre.png")
## 이음새가 벌어지는 높이, 부위만 골랐을 때 살짝 들리는 높이, 매달린 부품 위의 갈고리까지 (px)
const GAP := 40.0
const PEEK := 7.0
const REACH := 30.0
## 새 몸체 · 받침 · 룬이 들어오는 옆쪽 거리 (먼저 것은 반대쪽으로 빠진다), 새 무기가 내려오는 높이
const ENTER := 34.0
## 흔들림: 밧줄이 도르래에서 · 짐이 갈고리에서 (빠르기의 제곱, 잦아듦), 매달 때와 놓을 때의 밀림
const ROPE_SWING := Vector2(24.0, 1.5)
const LOAD_SWING := Vector2(70.0, 3.4)
const PUSH := 0.17
const LET_GO := 1.3
## 부품이 제자리를 찾아가는 빠르기 (클수록 빠름)
const FOLLOW := 12.0
const LOWER_SEC := 0.36
## 통째로 지을 때: 받침이 들리는 높이 (GAP 에 견준 몫) · 매달려 보이는 초 · 이만큼 바뀌면 탑을 새로 짓는다
const BASE_GAP := 0.62
const HOLD_SEC := 0.40
const MANY_PARTS := 3
const NEXT_SEC := 0.18
const DYE_SEC := 0.62
## 마지막 이음새가 닿은 뒤 손을 떼기까지
const REST_SEC := 0.24
const FADE_SEC := 0.24
## 한꺼번에 사라지는 중인 그림의 수 (빠르게 넘겨 볼 때 쌓이지 않게)
const MANY := 4
## 과녁을 겨눌 때 한 방향씩 도는 초 · 쏠 때 밀리는 폭(px)과 돌아오는 빠르기
const AIM_SEC := 0.05
const RECOIL := 7.0
const RECOIL_EASE := 11.0

## 매달려 있는 (아직 끼우지 않은) 부위
var hanging: Array[String] = []
var drafted := false:
	set(value):
		finish_swap()
		drafted = value
		_calm()
		for layer: String in TowerArt.LAYERS:
			(_rects[layer] as TextureRect).material = _paint(layer) if value else null
		_place_all()
## 부위가 제자리에서 떨어진 거리. _apart = 바로 아래 것에서 잰 값 (무기 · 룬은 몸체에서), _offset = 그것을 더한 화면의 값
var _offset := {}
var _apart := {}
var _apart_goal := {}
var _apart_from := {}
var _crew: Array[String] = []
## 도르래의 자리 (이 칸의 좌표, tower_draft 가 알려 준다)
var pulley := Vector2.ZERO
var _tilt := Vector2.ZERO
var _tilt_speed := Vector2.ZERO
var _slack := 0.0
var _grip := 0.0
## 내려오며 차례로 맞물리는 이음새 (아래부터) · 갈고리가 짐을 놓는 때
var _beats: Array[String] = []
var _let_go := 0.0
## 통째로 짓는 중 (초, 음수 = 아님). 기다리게 하지 않는다: 다음 조작이 오면 바로 끝난다
var _raising := -1.0
## 다음에 보일 조립은 다른 탑이다 (특별 1/2/3) → 같은 부품이 있어도 통째로 새로 짓는다
var afresh := false
var _dye := {}
var _seen := {}
var _home := {}
var _inks := {}
var _frames := {}
var _frames_of := ""
## 뒤에서 미리 읽어 붙들어 둔 부품 그림 (경로 → 그림) · 아직 읽을 경로. 책을 덮으면 놓는다
var _kept := {}
var _to_read: Array[String] = []
var _hits: Array[Dictionary] = []
var _lowering := -1.0
var _last_hit := 0.0
var _since_hit := 9.0
var _swing_t := 9.0
var _hook := Vector2.ZERO
var _peek := ""
## 시험 전투이 겨누는 방향 (TowerArt.DIR_FRAMES 의 번호, -1 = 천천히 돌아 보인다)
var aim := -1:
	set(value):
		if value < 0 and aim >= 0:
			_turn_t = 0.0
		aim = value
var _since_shot := 9.0
var _bursts: Array[Dictionary] = []
var _dust := Control.new()
var _ghosts: Array[TextureRect] = []


func _init() -> void:
	_calm()


func _ready() -> void:
	super()
	_dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dust.draw.connect(func() -> void:
		for burst: Dictionary in _bursts:
			Dust.puff(_dust, burst))
	add_child(_dust)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_kept.clear()
			_to_read.clear())


func _calm() -> void:
	for ghost: TextureRect in _ghosts:
		ghost.queue_free()
	_ghosts.clear()
	_bursts.clear()
	_dust.queue_redraw()
	hanging.clear()
	_hits.clear()
	_lowering = -1.0
	_raising = -1.0
	_put_down()
	for slot: String in TowerArt.SLOTS:
		_dye[slot] = 1.0
		_seen[slot] = 1.0


## 모두 제자리에, 사슬은 풀린 채로
func _put_down() -> void:
	_crew.clear()
	_slack = 0.0
	for slot: String in TowerArt.SLOTS:
		_offset[slot] = Vector2.ZERO
		_apart[slot] = Vector2.ZERO
		_apart_goal[slot] = Vector2.ZERO


func _paint(layer: String) -> ShaderMaterial:
	if not _inks.has(layer):
		var ink := ShaderMaterial.new()
		ink.shader = INK
		ink.set_shader_parameter("fibre", FIBRE)
		_inks[layer] = ink
	return _inks[layer]


static func _slot_of(layer: String) -> String:
	return "body" if layer == "front" else layer


## 이 부위들을 갈아 끼울 때 벌어지는 이음새 (바로 아래 것에서 잰 값): 몸체는 받침에서, 무기와 룬은 몸체에서. 룬은 몸체 옆으로 빠져나온다
func _open(slots: Array[String], gap: float) -> Dictionary:
	var lift := Vector2(0, -gap)
	var rune := Vector2.ZERO
	if slots.has("rune"):
		var side := (_home.get("rune", Rect2()) as Rect2).size.x
		rune = Vector2(-side * 1.5 - 34.0, -side * 0.35) if gap > PEEK else Vector2(-PEEK, -PEEK * 0.5)
	if slots.size() == TowerArt.SLOTS.size():
		return { "base": lift * BASE_GAP, "body": lift, "weapon": lift, "rune": rune }
	return { "base": Vector2.ZERO, "body": lift if slots.has("base") or slots.has("body") else Vector2.ZERO,
			"weapon": lift if slots.has("body") or slots.has("weapon") else Vector2.ZERO, "rune": rune }


## 화면에서의 자리 → 바로 아래 것에서 잰 자리. 아래 것이 바뀌어도 위에 있던 것은 그 자리에서 이어 움직인다
func _seat(spots: Dictionary) -> void:
	var body: Vector2 = spots["body"]
	_apart = { "base": spots["base"], "body": body - _footing(spots["base"]), "weapon": (spots["weapon"] as Vector2) - body, "rune": (spots["rune"] as Vector2) - body }
	_stack()


func _stack() -> void:
	var body: Vector2 = (_apart["body"] as Vector2) + _footing(_apart["base"])
	_offset = { "base": _apart["base"], "body": body, "weapon": body + (_apart["weapon"] as Vector2), "rune": body + (_apart["rune"] as Vector2) }


## 받침까지 매달려 있으면 몸체도 받침을 따라간다 (받침만 옆에서 들어올 때는 아니다)
func _footing(base: Vector2) -> Vector2:
	return base if _crew.has("base") else Vector2.ZERO


## parts = 갈아 끼운 뒤의 조립, slots = 그 가운데 새것. 원래 부품은 옆으로 빠지고 새 부품이 잉크 그림으로 내려와 매달린다
func hang(parts: Dictionary, slots: Array[String]) -> void:
	if is_busy() or (parts == _equipped and hanging == slots):
		return
	if _raising >= 0.0 or _cascade >= 0.0:
		finish_swap()
	var whole := slots.size() == TowerArt.SLOTS.size()
	_send_off(parts, whole)
	var before := _equipped
	_equipped = parts.duplicate()
	hanging = slots.duplicate()
	if slots.has("weapon"):
		_dir = TowerArt.SOUTH
	_retexture()
	_apart_goal = _open(slots, GAP)
	var spots := _offset.duplicate()
	_crew.clear()
	if whole:
		_crew = ["base", "body", "weapon", "rune"]
	elif hanging.has("base") or hanging.has("body"):
		_crew = ["body", "weapon"]
		if not hanging.has("rune"):
			_crew.append("rune")
	elif hanging.has("weapon"):
		_crew = ["weapon"]
	var body_goal: Vector2 = (_apart_goal["body"] as Vector2) + _footing(_apart_goal["base"])
	for slot: String in TowerArt.SLOTS:
		var fresh := slots.has(slot)
		_dye[slot] = 0.0 if fresh else 1.0
		if whole:
			_seen[slot] = 0.0
			spots[slot] = (_apart_goal[slot] as Vector2) + (Vector2.ZERO if slot == "base" else body_goal if slot != "body" else _apart_goal["base"] as Vector2) + Vector2(0, -ENTER)
		elif fresh and before.get(slot, "") != parts[slot]:
			_seen[slot] = 0.0
			var goal: Vector2 = _apart_goal[slot]
			if slot == "weapon" or slot == "rune":
				goal += body_goal
			var from := (spots[slot] as Vector2).clamp(goal.min(Vector2.ZERO), goal.max(Vector2.ZERO))
			spots[slot] = from + (Vector2(0, -ENTER) if slot == "weapon" else Vector2(ENTER, 0))
	_seat(spots)
	_swing_t = 0.0
	if not _crew.is_empty():
		_tilt_speed += Vector2(-PUSH, -PUSH * 1.6) * Calm.shake()


## 고르기를 그만둔다: 매달린 것은 거두고 지금 조립으로. peek = 살짝 들어 보일 부위
func rest(parts: Dictionary, peek := "") -> void:
	if is_busy() or parts.is_empty() or (_raising >= 0.0 and parts == _equipped):
		return
	if _raising >= 0.0:
		finish_swap()
	_peek = peek
	if not hanging.is_empty():
		if parts == _equipped:
			return
		_send_off(parts)
		_equipped = parts.duplicate()
		hanging.clear()
		_retexture()
		for slot: String in TowerArt.SLOTS:
			_dye[slot] = 1.0
			_seen[slot] = 1.0
	var picked: Array[String] = []
	if peek != "":
		picked.append(peek)
	_apart_goal = _open(picked, PEEK)


## 부품 그림을 뒤에서 한 장씩 읽어 둔다: 누르는 순간 디스크에서 읽으면 15~60ms 멈칫한다. 지금 펼친 부위부터
func warm(slot_first: String) -> void:
	_to_read.clear()
	for mine: bool in [true, false]:
		for id: String in GameDB.tower_parts:
			var slot := str((GameDB.tower_parts[id] as Dictionary).get("slot", ""))
			if (slot == slot_first) != mine:
				continue
			for path: String in [TowerArt.texture_path(id), TowerArt.front_path(id) if slot == "body" else ""]:
				if path != "" and not _kept.has(path) and not _to_read.has(path):
					_to_read.append(path)


func _read_ahead() -> void:
	if _to_read.is_empty():
		return
	var path := _to_read[0]
	var tex := LateArt.take(path)
	if tex != null:
		_kept[path] = tex
	if tex != null or not LateArt.waiting(path):
		_to_read.pop_front()


## 책을 펼 때: 탑이 도면의 잉크 그림으로 나타나 아래층부터 채색된다 (음수 = 기다리는 시간)
func reveal() -> void:
	if not drafted or is_busy() or not hanging.is_empty():
		return
	_dye["base"] = -0.25
	_dye["body"] = -0.60
	_dye["rune"] = -0.95
	_dye["weapon"] = -1.05
	_pose()


## 손에 든 부품을 놓은 자리에서 내려오게 한다 (끌어다 놓기)
func from_hand(slot: String, at: Vector2) -> void:
	if drafted and hanging.has(slot):
		var spots := _offset.duplicate()
		spots[slot] = (at - (_home[slot] as Rect2).get_center()).clamp(size * -0.7, size * 0.7)
		_seat(spots)


func show_parts(parts: Dictionary, cascade := false) -> void:
	if not drafted:
		super(parts, cascade)
		return
	if not hanging.is_empty() and parts == _equipped and is_visible_in_tree():
		if not is_busy():
			_slot = hanging.back()
			_lower()
		return
	var whole := afresh
	afresh = false
	if is_busy() or _raising >= 0.0:
		finish_swap()
	var changed: Array[String] = []
	for slot: String in TowerArt.SLOTS:
		if _equipped.get(slot, "") != parts.get(slot, ""):
			changed.append(slot)
	if cascade and not _equipped.is_empty() and is_visible_in_tree() and (whole or not changed.is_empty()):
		if whole or changed.size() >= MANY_PARTS:
			changed.assign(TowerArt.SLOTS)
		hanging.clear()
		hang(parts, changed)
		_raising = 0.0
		return
	_calm()
	if _equipped.get("weapon", "") != parts.get("weapon", ""):
		_dir = TowerArt.SOUTH
	super(parts)


func swap(slot: String, part_id: String) -> void:
	if not drafted:
		super(slot, part_id)
		return
	if _raising >= 0.0:
		finish_swap()
	if is_busy() or (_equipped.get(slot, "") == part_id and not hanging.has(slot)):
		return
	if _equipped.get(slot, "") != part_id:
		var parts := _equipped.duplicate()
		parts[slot] = part_id
		var slots: Array[String] = [slot]
		hang(parts, slots)
	_slot = slot
	_lower()


func _lower() -> void:
	_busy = 0 if _raising >= 0.0 else 1
	_lowering = 0.0
	_apart_from = _apart.duplicate()
	_hits.clear()
	_beats.clear()
	for joint: String in ["base", "body", "weapon"]:
		if (_apart_goal[joint] as Vector2).y < -PEEK:
			_hits.append({ "at": LOWER_SEC + NEXT_SEC * _beats.size(), "joint": joint })
			_beats.append(joint)
	_let_go = LOWER_SEC + NEXT_SEC * maxi(0, _beats.size() - 1)
	if hanging.has("rune"):
		_hits.append({ "at": _rune_at() + (NEXT_SEC if _crew.has("base") else 0.0), "joint": "rune" })
	_last_hit = 0.0
	for hit: Dictionary in _hits:
		_last_hit = maxf(_last_hit, float(hit["at"]))
	if not is_visible_in_tree():
		finish_swap()
	else:
		Sfx.play("part_lift")


## 룬이 홈으로 날아가기 시작하는 때: 통째로 지을 때는 탑이 다 선 다음
func _rune_at() -> float:
	return _let_go if _crew.has("base") else LOWER_SEC


## 사슬째 내려온다. 몸체와 무기가 함께 들려 있으면 그 사이는 그대로인 채 내려오다가, 몸체가 받침에 앉은 다음 무기가 몸체에 앉는다
func _descend(delta: float) -> void:
	_lowering += delta
	var k := clampf(_lowering / LOWER_SEC, 0.0, 1.0)
	var slide := pow(1.0 - k, 2.4)
	var fall := 1.0 - pow(k, 1.9)
	for slot: String in TowerArt.SLOTS:
		var from: Vector2 = _apart_from[slot]
		_apart[slot] = Vector2(from.x * slide, from.y * fall)
	for i: int in range(1, _beats.size()):
		var from: Vector2 = _apart_from[_beats[i]]
		var j := clampf((_lowering - LOWER_SEC - NEXT_SEC * (i - 1)) / NEXT_SEC, 0.0, 1.0)
		_apart[_beats[i]] = Vector2(from.x * slide, lerpf(clampf(from.y, -GAP, 0.0), from.y, fall) * (1.0 - pow(j, 1.9)))
	if _crew.has("base"):
		var j := clampf((_lowering - _rune_at()) / NEXT_SEC, 0.0, 1.0)
		_apart["rune"] = (_apart_from["rune"] as Vector2) * (1.0 - j * j)
	_slack = minf(_slack, 1.0 - k)
	for hit: Dictionary in _hits.duplicate():
		if _lowering >= float(hit["at"]):
			_hits.erase(hit)
			_strike(str(hit["joint"]))
	if _hits.is_empty() and _lowering >= _last_hit + REST_SEC:
		finish_swap()


## 이음새가 닿은 순간: 먼지 · 쿵 · 물감이 차오르기 시작
func _strike(joint: String) -> void:
	_since_hit = 0.0
	var spot: Rect2 = _home[joint]
	var at := spot.get_center() if joint == "rune" else Vector2(size.x * 0.5, spot.end.y - 10.0)
	_bursts.append({ "at": at, "age": 0.0, "wide": minf(spot.size.x * 0.5, 74.0), "ring": joint == "rune" })
	Sfx.play("part_join")
	if _raising >= 0.0:
		_dye[joint] = maxf(float(_dye[joint]), 0.02)
	if _hits.is_empty():
		_peek = ""
		_tilt = Vector2.ZERO
		_tilt_speed = Vector2(LET_GO, 0.0) * Calm.shake()
		for slot: String in hanging:
			_dye[slot] = maxf(float(_dye[slot]), 0.02)


func finish_swap() -> void:
	if not drafted or _cascade >= 0.0:
		super()
		return
	var whole := _raising >= 0.0
	if not is_busy() and not whole:
		return
	_busy = 0
	_lowering = -1.0
	_raising = -1.0
	_hits.clear()
	for slot: String in hanging:
		_dye[slot] = maxf(float(_dye[slot]), 0.02)
	hanging.clear()
	_put_down()
	_pose()
	if whole:
		built.emit()
	else:
		landed.emit(_slot)


func _process(delta: float) -> void:
	if not drafted:
		super(delta)
		return
	if _cascade >= 0.0:
		for layer: String in ["base", "body", "weapon"]:
			var land := 0.15 + float(STAGGER[layer])
			if _cascade < land and _cascade + delta >= land:
				Sfx.play("part_join")
		_assemble_set(delta)
		return
	if _equipped.is_empty():
		return
	_read_ahead()
	_turn(delta)
	_swing_t += delta
	_since_hit += delta
	_since_shot += delta
	if _raising >= 0.0:
		_raising += delta
		if _lowering < 0.0 and _raising >= HOLD_SEC:
			_lower()
	if _lowering >= 0.0:
		_descend(delta)
	var near := 1.0 - exp(-delta * FOLLOW)
	for slot: String in TowerArt.SLOTS:
		if _lowering < 0.0:
			_apart[slot] = (_apart[slot] as Vector2).lerp(_apart_goal[slot], near)
		if not hanging.has(slot) or _lowering >= 0.0:
			if float(_dye[slot]) != 0.0:
				_dye[slot] = minf(1.0, float(_dye[slot]) + delta / DYE_SEC)
		_seen[slot] = minf(1.0, float(_seen[slot]) + delta / FADE_SEC)
	_stack()
	_swing(delta)
	_reel(delta)
	_pose()
	_age_dust(delta)


## 무기의 여러 방향 그림은 뒤에서 읽어 붙들어 둔다. 돌 때마다 디스크에서 읽으면 멈칫한다 (아직이면 읽힐 때까지 그대로)
func _turn(delta: float) -> void:
	_turn_t += delta
	var way := 1
	var goal := TowerArt.SOUTH if _held() else aim
	if goal >= 0:
		if _dir == goal:
			return
		way = 1 if posmod(goal - _dir, 8) <= 4 else -1
	var pace := AIM_SEC if goal >= 0 else TURN_SEC
	if _turn_t < pace or not _next_frame(posmod(_dir + way, 8)):
		return
	_turn_t = fmod(_turn_t, pace)
	_dir = posmod(_dir + way, 8)
	(_rects["weapon"] as TextureRect).texture = _texture_for("weapon")
	(_rects["weapon"] as TextureRect).flip_h = TowerArt.DIR_FRAMES[_dir][1]
	_home["weapon"] = _rect_for("weapon")


func _next_frame(next: int) -> bool:
	var weapon := part("weapon")
	if weapon != _frames_of:
		_frames_of = weapon
		_frames.clear()
	var frame: int = TowerArt.DIR_FRAMES[next][0]
	if not _frames.has(frame):
		var path := TowerArt.texture_path(weapon, frame)
		var tex := LateArt.take(path)
		if tex == null:
			return path == "" or not LateArt.waiting(path)
		_frames[frame] = tex
	return true


func _retexture() -> void:
	for layer: String in TowerArt.LAYERS:
		(_rects[layer] as TextureRect).texture = _texture_for(layer)
	_measure()


func _measure() -> void:
	for layer: String in TowerArt.LAYERS:
		_home[layer] = _rect_for(layer)
	(_rects["weapon"] as TextureRect).flip_h = TowerArt.DIR_FRAMES[_dir][1]


func _place_all() -> void:
	super()
	if drafted and not _equipped.is_empty():
		_measure()
		_pose()


func _pose() -> void:
	var kick := _kick(_since_hit)
	var ground := Vector2(size.x * 0.5, size.y - BOTTOM_MARGIN)
	var hung := hook()
	_stage.position = Vector2(sin(_since_hit * 90.0) * kick * Calm.shake(), 0.0)
	for layer: String in TowerArt.LAYERS:
		var slot := _slot_of(layer)
		var piece: TextureRect = _rects[layer]
		var home: Rect2 = _home.get(layer, Rect2())
		var away: Vector2 = _offset[slot]
		piece.size = home.size
		piece.position = home.position + away
		piece.rotation = 0.0
		piece.scale = Vector2.ONE
		piece.pivot_offset = ground - piece.position
		if _aboard(slot):
			piece.pivot_offset = _hook - piece.position
			piece.position += hung - _hook
			piece.rotation = _tilt.y * _slack
		elif slot == "rune" and hanging.has(slot):
			var far := clampf(away.length() / 90.0, 0.0, 1.0)
			piece.pivot_offset = home.size * 0.5
			piece.scale = Vector2.ONE * (1.0 + 0.45 * far)
			piece.rotation = -far * TAU * 0.5 if _lowering >= 0.0 else sin(_swing_t * 1.7) * 0.06
		else:
			piece.scale = Vector2(1.0 + kick * 0.022, 1.0 - kick * 0.030)
			if slot == "weapon" and _since_shot < 0.5:
				var back := exp(-_since_shot * RECOIL_EASE)
				var away_from := 1.0 if _dir > TowerArt.SOUTH else -1.0
				piece.position += Vector2(away_from, -0.5) * RECOIL * back
				piece.rotation = 0.012 * back * away_from
		piece.modulate = Color(1, 1, 1, float(_seen[slot]))
		_paint(layer).set_shader_parameter("dye", maxf(0.0, float(_dye[slot])))


## 이 부위가 지금 사슬에 매달려 함께 흔들리나
func _aboard(slot: String) -> bool:
	return _slack > 0.001 and _crew.has(slot)


## 사슬에 매달린 것의 한 점이 흔들려 간 자리
func _carry(slot: String, at: Vector2) -> Vector2:
	return hook() + (at - _hook).rotated(_tilt.y * _slack) if _aboard(slot) else at


## 밧줄은 도르래에서, 짐은 갈고리에서 흔들린다. 짐은 밧줄을 뒤따른다
func _swing(delta: float) -> void:
	var step := minf(delta, 0.034)
	var breath := 0.007 * sin(_swing_t * 1.5) * Calm.shake()
	_tilt_speed.x += ((breath - _tilt.x) * ROPE_SWING.x - _tilt_speed.x * ROPE_SWING.y) * step
	_tilt.x = clampf(_tilt.x + _tilt_speed.x * step, -0.16, 0.16)
	_tilt_speed.y += ((_tilt.x - _tilt.y) * LOAD_SWING.x - _tilt_speed.y * LOAD_SWING.y) * step
	_tilt.y = clampf(_tilt.y + _tilt_speed.y * step, -0.10, 0.10)
	if _lowering < 0.0:
		_slack = move_toward(_slack, 1.0 if _held() else 0.0, delta * 5.0)


## 갈고리: 빈 갈고리는 내려와 짐을 걸고, 건 다음부터는 짐과 꼭 같이 오르내린다
func _reel(delta: float) -> void:
	var goal := _hook_goal()
	if _hook == Vector2.ZERO:
		_hook = goal
	_grip = move_toward(_grip, 1.0, delta * 4.5) if _held() else 0.0
	var near := 1.0 - exp(-delta * FOLLOW)
	_hook = goal if _grip >= 1.0 else _hook.lerp(goal, lerpf(near, 1.0, _grip * _grip))


## 부품이 다 맞물려 물감이 차오르기 시작했나 (조합의 연출이 이어받는 때)
func fitted() -> bool:
	return drafted and not _equipped.is_empty() and not is_busy() and hanging.is_empty() and TowerArt.SLOTS.all(func(slot: String) -> bool: return float(_dye[slot]) >= 0.4)


## 조합을 이룬 두 부품을 타고 오르는 물빛 (0 · 1 = 없음)
func shine(k: float, tone: Color) -> void:
	for layer: String in ["body", "front", "weapon"]:
		_paint(layer).set_shader_parameter("sheen", k)
		_paint(layer).set_shader_parameter("sheen_tone", tone)


## 쿵: 탑 전체가 한 번 눌렸다 편다
func thump() -> void:
	_since_hit = 0.0


## 조립이 끝나 물감까지 다 찼나 (시험 전투을 해도 되나)
func settled() -> bool:
	if not drafted or _equipped.is_empty() or is_busy() or _cascade >= 0.0 or not hanging.is_empty():
		return false
	return TowerArt.SLOTS.all(func(slot: String) -> bool: return float(_dye[slot]) >= 1.0)


func aimed() -> bool:
	return aim < 0 or _dir == aim


func recoil() -> void:
	_since_shot = 0.0


## 포구의 자리. tip = 왼쪽 앞을 본 무기 그림에서의 자리 (0..1). 오른쪽 앞을 보면 좌우가 바뀐다
func muzzle(tip: Vector2) -> Vector2:
	var piece: TextureRect = _rects["weapon"]
	return piece.position + piece.size * Vector2(tip.x if piece.flip_h else 1.0 - tip.x, tip.y)


func _fit_scale() -> float:
	if not drafted:
		return super()
	super()
	var tall := size.y - BOTTOM_MARGIN - GAP * 2.0 - REACH
	return maxf(0.05, minf(tall / maxf(1.0, _max_height), size.x / 470.0))


## 기중기가 짐을 들고 있나 (룬은 손으로 끼운다). 마지막 이음새가 닿으면 놓는다
func _held() -> bool:
	return (hanging.has("base") or hanging.has("body") or hanging.has("weapon")) and not (_lowering >= 0.0 and _lowering >= _let_go)


## 지금 도면에 보이는 조립 (매달린 것 포함)
func shown() -> Dictionary:
	return _equipped


## 지금 보이는 부품 (매달린 것 포함)
func part(slot: String) -> String:
	return str(_equipped.get(slot, ""))


## 갈고리가 있을 자리: 들린 것이 있으면 그 꼭대기 위, 없으면 도르래 가까이
func _hook_goal() -> Vector2:
	var top := (_home["weapon"] as Rect2).position.y + (_offset["weapon"] as Vector2).y
	return Vector2(size.x * 0.5, maxf(4.0, top - REACH) if _held() else minf(6.0, top - REACH - 26.0))


func hook() -> Vector2:
	var turn := _tilt.x * (_slack if _held() or _slack > 0.0 else 1.0)
	return pulley + (_hook - pulley).rotated(turn)


## 짐을 잡은 밧줄들 [어디서, 어디까지]. 갈고리 → 무기, 무기 → 몸체 (무기가 몸체에 얹힌 채면 갈고리 → 몸체)
func slings() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if not _held() or _crew.is_empty():
		return out
	var parted := (_apart["weapon"] as Vector2).y < -PEEK * 1.6
	var first := "weapon" if parted or not _crew.has("body") else "body"
	var eye := hook() + Vector2(0, 13)
	for end: Vector2 in _shoulders(first):
		out.append(PackedVector2Array([eye, eye.lerp(_carry(first, end), smoothstep(0.0, 1.0, _grip))]))
	return out


## 무기와 몸체를 잇는 밧줄 둘 (앞에서 보인다): 갈고리가 무기를, 무기가 몸체를 끌어 올린다
func links() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if not _held() or not _crew.has("body"):
		return out
	if (_apart["weapon"] as Vector2).y < -PEEK * 1.6:
		var spot: Rect2 = _home["weapon"]
		spot.position += _offset["weapon"]
		var ends := _shoulders("body")
		for i: int in 2:
			var from := _carry("weapon", Vector2(size.x * 0.5 + (-1.0 if i == 0 else 1.0) * (_home["body"] as Rect2).size.x * 0.235, spot.end.y - 26.0 * _scale))
			out.append(PackedVector2Array([from, from.lerp(_carry("body", ends[i]), smoothstep(0.0, 1.0, _grip))]))
	if _crew.has("base") and (_apart["body"] as Vector2).y < -PEEK * 1.6:
		var body: Rect2 = _home["body"]
		var ends := _shoulders("base")
		for i: int in 2:
			var from := _carry("body", body.position + (_offset["body"] as Vector2) + body.size * Vector2(0.06 + 0.88 * i, 0.94))
			out.append(PackedVector2Array([from, from.lerp(_carry("base", ends[i]), smoothstep(0.0, 1.0, _grip))]))
	return out


func _shoulders(slot: String) -> PackedVector2Array:
	var spot: Rect2 = _home[slot]
	spot.position += _offset[slot]
	var depth := 0.62 if slot == "weapon" else 0.13
	var inset := 0.16 if slot == "weapon" else 0.05
	return PackedVector2Array([spot.position + spot.size * Vector2(inset, depth), spot.position + spot.size * Vector2(1.0 - inset, depth)])


## 도면의 이름표가 가리키는 점: 무기가 돌아도 흔들리지 않게 앞을 볼 때의 자리로 잰다. 매달린 것은 흔들림까지 따라간다
func mark(slot: String) -> Vector2:
	var spot: Rect2 = _home.get(slot, Rect2())
	var away: Vector2 = _offset[slot]
	var half := spot.size.x * 0.5
	var at := Vector2(spot.get_center().x + half * (0.80 if slot == "body" else 0.86), spot.position.y + spot.size.y * (0.70 if slot == "body" else 0.60))
	if slot == "weapon":
		var body: Rect2 = _home.get("body", Rect2())
		at = Vector2(size.x * 0.5 + body.size.x * 0.17, spot.end.y - 32.0 * _scale)
	elif slot == "rune":
		at = spot.get_center() + Vector2(half * (1.1 if hanging.has(slot) else 0.8), 0)
	return _carry(slot, at + away)


## 이음새를 잇는 점선의 두 끝들 (벌어진 곳만)
func joints() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var base: Rect2 = _home.get("base", Rect2())
	var body: Rect2 = _home.get("body", Rect2())
	var lift: Vector2 = _offset["body"]
	if (_apart["body"] as Vector2).y < -PEEK * 1.6:
		for side: float in [-0.34, 0.34]:
			var x := size.x * 0.5 + body.size.x * side
			out.append(PackedVector2Array([_carry("body", Vector2(x, body.end.y + lift.y - 8.0 * _scale)), _carry("base", Vector2(x, base.position.y + (_offset["base"] as Vector2).y + 52.0 * _scale))]))
	var top: Vector2 = _offset["weapon"]
	if top.y - lift.y < -PEEK * 1.6:
		for side: float in [-0.12, 0.12]:
			var x := size.x * 0.5 + body.size.x * side
			out.append(PackedVector2Array([_carry("weapon", Vector2(x, body.position.y + top.y + 20.0 * _scale)), _carry("body", Vector2(x, body.position.y + lift.y + 66.0 * _scale))]))
	if (_apart["rune"] as Vector2).x < -PEEK * 1.6:
		var home: Rect2 = _home["rune"]
		out.append(PackedVector2Array([home.get_center() + (_offset["rune"] as Vector2) + Vector2(home.size.x * 0.75, 0), _carry("body", home.get_center() + lift - Vector2(home.size.x * 0.2, 0))]))
	return out


## 이음새가 움직이는 중인가 (지시선을 다시 그릴 때)
func stirring() -> bool:
	if _lowering >= 0.0 or _cascade >= 0.0 or _slack > 0.0 or not hanging.is_empty():
		return true
	for slot: String in TowerArt.SLOTS:
		if (_apart[slot] as Vector2).distance_squared_to(_apart_goal[slot]) > 0.02:
			return true
	return false


## 빠지는 부품: 물감이 있던 것은 옆으로 빼내고, 잉크 그림이던 것은 그 자리에서 지운다
func _send_off(next: Dictionary, whole := false) -> void:
	if not is_visible_in_tree():
		return
	while _ghosts.size() > MANY:
		(_ghosts.pop_front() as TextureRect).queue_free()
	for layer: String in TowerArt.LAYERS:
		var slot := _slot_of(layer)
		var piece: TextureRect = _rects[layer]
		if (_equipped.get(slot, "") == next.get(slot, "") and not whole) or piece.texture == null:
			continue
		var ghost := TextureRect.new()
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.texture = piece.texture
		ghost.flip_h = piece.flip_h
		ghost.material = _paint(layer).duplicate() as ShaderMaterial
		ghost.size = piece.size
		ghost.position = piece.position
		ghost.pivot_offset = piece.pivot_offset
		ghost.rotation = piece.rotation
		ghost.set_meta("slide", 0.0 if hanging.has(slot) and not whole else -74.0)
		ghost.set_meta("age", 0.0)
		ghost.set_meta("start", ghost.position)
		_stage.add_child(ghost)
		_stage.move_child(ghost, piece.get_index())
		_ghosts.append(ghost)


func _age_dust(delta: float) -> void:
	for ghost: TextureRect in _ghosts.duplicate():
		var age := float(ghost.get_meta("age")) + delta / 0.3
		ghost.set_meta("age", age)
		ghost.position = (ghost.get_meta("start") as Vector2) + Vector2(float(ghost.get_meta("slide")) * age * (2.0 - age), 0)
		ghost.modulate.a = maxf(0.0, 1.0 - age) * 0.9
		if age >= 1.0:
			_ghosts.erase(ghost)
			ghost.queue_free()
	if _bursts.is_empty():
		return
	for burst: Dictionary in _bursts.duplicate():
		burst["age"] = float(burst["age"]) + delta / 0.55
		if float(burst["age"]) >= 1.0:
			_bursts.erase(burst)
	_dust.queue_redraw()
