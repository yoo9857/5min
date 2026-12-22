## 가림 연출 검사: 용사를 수호 나무 · 타워 · 숲 나무 둘레로 0.1칸씩 옮기며 찍어, 가리는 것(나무)의 그림이
##   (1) 용사를 가리지 않을 때는 그대로인지 (용사가 앞에 있거나, 나무 그림과 겹치지 않을 때)       → clear
##   (2) 한 걸음에 확 바뀌지 않는지 (깜빡임 · 그리기 방식이 번갈아 바뀜 · 창이 한 번에 열림)        → jump
##   (3) 용사가 나무 뒤에 가려질 때는 용사가 비쳐 보이는지                                             → seen
## 를 숫자로 본다. 2026-12-17: 수호 나무의 머리 반쪽 실루엣 · 용사가 오갈 때 잎 모양이 번갈아 바뀜 · 잎 위로 빠져나가도 반투명 —
## 사람 눈에 먼저 걸렸던 것을 기계가 먼저 잡게.
## 걸음마다 두 장: 용사가 그 자리에 있을 때 / 용사를 숨겼을 때 (두세 프레임 사이라 바람 · 반짝임 같은 시간 연출 차이가 작다).
## 나무 그림 자리 = 나무를 숨기고 찍은 장면과 달라지는 점. 두 장의 차이를
##   나무 그림 자리 중 용사 둘레 상자(머리 위 체력 막대까지) 밖에서 잰 것 = 용사 때문에 나무가 바뀐 만큼 (effect)
##   용사 몸 상자 안의 나무 그림 자리에서 잰 것 = 용사가 비쳐 보이는 만큼 (seen)
##   godot --path . res://tools/verify/occlusion_sweep.tscn [-- --stage=forest_7]  (기본 forest_1, 창 크기와 상관없이 720×1280 으로 그린다)
## 결과: evidence/occlusion_<시각>/ (경로마다 띠 그림 · summary.json). 종료 코드 = 어긋난 경로 수
extends Node

const STEP := 0.1
## 그림을 이만큼 줄여 비교한다 (빠르게)
const SHRINK := 2
## 나무 그림 자리: 나무를 숨겼을 때와 이만큼(0~255) 넘게 다르고, 같은 장면을 다시 찍었을 때 STILL_MAX 안으로 같은 점
## (반딧불 · 꽃가루처럼 시간에 따라 움직이는 점은 뺀다), 이웃 8점 중 NEIGHBORS 이상이 같은 자리인 점만 (흩어진 점을 뺀다)
const MASK_MIN := 8
const STILL_MAX := 3
const NEIGHBORS := 5
## 숲 나무는 그림 자리가 이만큼(줄인 그림의 점) 넘는 것을 고른다 (작은 나무 · 거의 가려진 나무는 재기 어렵다)
const TREE_MIN_POINTS := 2500
const TREE_TRIES := 8
## 용사 둘레 상자 (월드, 발 기준 카메라 오른쪽 · 위쪽): 체력 막대 · 무기까지 덮는 상자 · 몸 상자
## (발밑 그림자 · 사제 발밑 빛까지 아래로 0.8)
const AROUND := Rect2(-1.7, -0.8, 3.4, 3.8)
## 용사 둘레 상자 밖에 남은 나무 그림이 이보다 적은 걸음은 clear · jump 를 재지 않는다 (작은 나무가 상자에 거의 다 들어가면
## 남은 몇 점에 용사 그림자 · 빛만 남아 평균이 크게 튄다 — 2026-12-17 숲 6 의 44)
const OUTSIDE_MIN := 1000
const BODY := Rect2(-0.4, 0.1, 0.8, 1.9)
## (1) 가리지 않을 때 나무가 바뀐 만큼의 상한 (0~255 평균) = 그 물체의 시간 잡음(같은 장면 두 장의 차이) + CLEAR_MARGIN.
## 잡음: 숲 나무 0.15, 수호 나무 0.35 안팎. 여유에는 화면 빛 번짐(battle.gd glow)도 든다: 하얀 용사가 생기고 없어지면
## 둘레가 0.4~0.8 바뀐다. 잎이 빽빽한 숲(숲 10)은 바람에 흔들리는 잎 가장자리가 더해 1.7 까지 나온다.
## 잡으려는 것은 5(그리기 방식이 바뀜) ~ 25(나무 전체가 흐려짐)
const CLEAR_MARGIN := 2.0
## 앞뒤는 카메라 깊이로 잰다 (depth = 용사 발 깊이 − 밑동 깊이, 양수 = 뒤): 비탈에서는 땅 위 거리와 다르다 (높이 선 용사는 앞이 된다)
## 가리지 않음 = 몸 상자 중 나무 그림 비율이 이보다 작거나, 용사가 밑동보다 이만큼(깊이) 앞
const CLEAR_COVER := 0.08
const FRONT := 0.1
## (2) 한 걸음에 바뀐 만큼의 상한: 그 경로에서 바뀐 폭 × JUMP_SHARE + JUMP_FLOOR
const JUMP_SHARE := 0.3
const JUMP_FLOOR := 2.0
## (3) 가려짐 = 용사가 밑동보다 SEEN_BACK(깊이) 뒤이고 몸 상자 중 나무 그림 비율이 SEEN_COVER 이상 → 용사가 이만큼은 비쳐야.
## 밑동을 막 넘은 자리부터 본다: 그 순간 깊이 검사가 용사를 가리므로, 창 · 덮개가 늦으면 용사가 통째로 사라진다
const SEEN_BACK := 0.03
const SEEN_COVER := 0.6
const SEEN_MIN := 6.0
## (4) 뒤에 있다는 느낌: 용사가 UNDER_BACK(깊이) 보다 뒤에서 가려졌을 때 (덮개가 0 에서 올라오는 구간은 뺀다) 비치는 만큼(seen)이, 같은 물체 앞에서 나무 그림 위에 섰을 때의
## 중간값 × UNDER_MAX 보다 작아야 한다 (나무가 용사 위에 조금이라도 덮인다) → under. 2026-12-17 처음 제보: 수호 나무 뒤에 가도 앞처럼 보임
## 몸 상자의 UNDER_COVER 이상이 나무 그림 안일 때만 (잎 덩어리 가장자리는 그림이 성기고 반투명해 덮임이 약한 게 맞다)
const UNDER_MAX := 0.85
const UNDER_BACK := 0.6
const UNDER_COVER := 0.9
## 띠 그림에 몇 걸음마다 한 장
const STRIP_EVERY := 8

var _dir := ""
var _battle: Battle
var _hero: Player
var _region := Rect2i()
var _size := Vector2i()
var _mask := PackedByteArray()
var _noise := 0.0
## 전투를 창이 아닌 고정 크기 화면(SubViewport)에 띄운다: 창은 모니터 · 배율에 따라 요청보다 작게 열려(2026-12-17 598×880)
## 화면 좌표(unproject_position)와 캡처한 픽셀이 어긋났고, 용사 상자가 빗나가 용사 자신을 나무 변화로 셌다
const VIEW_SIZE := Vector2i(720, 1280)
var _view: SubViewport
## 캡처한 그림 픽셀 ÷ 화면 좌표 (고정 화면이라 1 — 다르면 summary 의 view 로 보인다)
var _px := Vector2.ONE
var _report: Array[Dictionary] = []
var _bad := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stage := "forest_1"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = arg.trim_prefix("--stage=")
	_dir = "res://evidence/occlusion_%s_%s/" % [stage, Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_occlusion.json")
	Profile.set_setting("language", "ko")
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	# 사제는 둘레를 도는 빛 구슬이 시간으로 움직여 용사 상자 밖을 들락거린다 — 둘레 장식이 없는 마법사로 잰다
	_battle.enter({ "class_id": "mage", "stage_id": stage })
	# 이 노드는 멈춤 중에도 돈다 (PROCESS_MODE_ALWAYS) — 전투는 멈춰야 카메라가 용사를 따라가지 않는다
	_battle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_view = SubViewport.new()
	_view.size = VIEW_SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_view.add_child(_battle)
	for i: int in 60:
		await get_tree().process_frame
	_hero = _battle._players[0]
	# 타워도 같은 투시 창을 쓴다: 시작 자리 가까운 빈자리에 대포를 하나 짓고 자리를 잡을 때까지 기다린다
	_battle._wallet.add(500)
	var start := Vector2(_hero.global_position.x, _hero.global_position.z)
	var spots := _battle._layout.build_spots(start, 1, 3.5, 6.0)
	if spots.is_empty():
		spots = _battle._layout.build_spots(start, 1, 3.5, 60.0)
	if not spots.is_empty():
		_hero.global_position = Vector3(spots[0].x, _battle._layout.height_at(spots[0]), spots[0].y)
		for i: int in 5:
			await get_tree().process_frame
		_battle.request_build("cannon")
		for i: int in 60:
			await get_tree().process_frame
	get_tree().paused = true
	# 꽃가루 · 반딧불 · 나뭇잎 · 비 (field_air) 는 멈춤과 상관없이 시간으로 움직여, 두 장 사이 차이에 끼어든다 (숲 9 의 비)
	var air := load("res://game/battle/field_air.gd") as Script
	for node: Node in _battle.find_children("*", "MultiMeshInstance3D", true, false):
		if node.get_script() == air:
			(node as Node3D).visible = false
	var stone := _battle.find_child("GuardianStone", true, false) as Node3D
	if stone != null:
		var hide := func(on: bool) -> void: stone.visible = not on
		await _target("guardian", stone.global_position, hide, [
			["back", Vector3(0.3, 0.0, 1.5), Vector3(0.3, 0.0, -9.0)],
			["behind_across", Vector3(-4.5, 0.0, -1.2), Vector3(4.5, 0.0, -1.2)],
			["front_across", Vector3(-4.5, 0.0, 1.2), Vector3(4.5, 0.0, 1.2)],
		])
	var towers := get_tree().get_nodes_in_group("towers")
	if not towers.is_empty():
		var tower := towers[0] as Node3D
		var hide_tower := func(on: bool) -> void: tower.visible = not on
		await _target("tower", tower.global_position, hide_tower, [
			["back", Vector3(0.2, 0.0, 1.2), Vector3(0.2, 0.0, -4.0)],
			["behind_across", Vector3(-2.5, 0.0, -0.7), Vector3(2.5, 0.0, -0.7)],
		])
	else:
		GameLog.warn("Verify", "타워를 짓지 못해 타워 검사를 건너뜀")
		_bad += 1
	var tried := 0
	for tree: Dictionary in _lone_trees():
		if tried >= TREE_TRIES:
			break
		tried += 1
		var mm := tree["mm"] as MultiMesh
		var index := int(tree["index"])
		var keep := mm.get_instance_transform(index)
		var hide := func(on: bool) -> void:
			mm.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), keep.origin) if on else keep)
		if await _target("forest_tree", tree["at"] as Vector3, hide, [
			["back", Vector3(0.2, 0.0, 1.0), Vector3(0.2, 0.0, -6.0)],
			["behind_across", Vector3(-3.5, 0.0, -0.6), Vector3(3.5, 0.0, -0.6)],
		], TREE_MIN_POINTS):
			break
	JsonIO.write(_dir + "summary.json", { "stage": stage, "view": str(_view.get_texture().get_size()),
			"paths": _report, "bad": _bad }, false)
	GameLog.info("Verify", "가림 연출 검사 %s: 어긋난 경로 %d → %s" % [stage, _bad, ProjectSettings.globalize_path(_dir)])
	get_tree().quit(_bad)


## 한 물체: 카메라를 고정하고, 나무 그림 자리를 구한 뒤 경로마다 걷는다. 그림 자리가 min_points 보다 작으면 걷지 않고 false
func _target(label: String, at: Vector3, hide: Callable, paths: Array, min_points := 0) -> bool:
	_battle._cam.position = Vector3(at.x, 0.0, at.z - 1.5) + _battle._cam_offset
	var tex_size := _view.get_texture().get_size()
	_px = Vector2(tex_size) / _view.get_visible_rect().size
	var p := Vector2i(_battle._cam.unproject_position(at) * _px)
	_region = Rect2i(p - Vector2i(Vector2(260, 520) * _px), Vector2i(Vector2(520, 640) * _px)).intersection(Rect2i(Vector2i.ZERO, tex_size))
	_size = _region.size / SHRINK
	_hero.visible = false
	_battle._update_hero_reveal()
	var shown := await _grab()
	var again := await _grab()
	hide.call(true)
	var hidden := await _grab()
	hide.call(false)
	var raw := PackedByteArray()
	raw.resize(_size.x * _size.y)
	for i: int in raw.size():
		raw[i] = 1 if _diff(shown, hidden, i) > MASK_MIN and _diff(shown, again, i) <= STILL_MAX else 0
	_mask.resize(raw.size())
	var covered := 0
	for y: int in _size.y:
		for x: int in _size.x:
			var i := y * _size.x + x
			_mask[i] = 1 if raw[i] == 1 and _neighbors(raw, x, y) >= NEIGHBORS else 0
			covered += _mask[i]
	if covered < min_points * _px.x * _px.y:
		GameLog.info("Verify", "%s: 그림 자리 %d 점 (%.1f, %.1f) — 작아서 건너뜀" % [label, covered, at.x, at.z])
		return false
	var noise_sum := 0
	for i: int in _mask.size():
		if _mask[i] == 1:
			noise_sum += _diff(shown, again, i)
	_noise = float(noise_sum) / float(covered)
	GameLog.info("Verify", "%s: 그림 자리 %d 점 (%.1f, %.1f) · 시간 잡음 %.2f" % [label, covered, at.x, at.z, _noise])
	var mask_img := Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGB8, shown)
	for i: int in _mask.size():
		if _mask[i] == 0:
			mask_img.set_pixel(i % _size.x, i / _size.x, Color(0.0, 0.0, 0.0))
	mask_img.save_png(_dir + "%s_mask.png" % label)
	var first := _report.size()
	for path: Array in paths:
		await _walk(label, at, str(path[0]), path[1] as Vector3, path[2] as Vector3)
	_judge_under(label, _report.slice(first))
	return true


## (4) 뒤에 있다는 느낌: 기준 = 같은 경로에서 밑동 바로 앞(깊이 −0.5 ~ −FRONT, 나무 그림 위 30% 이상)에 섰을 때의 seen 중간값.
## 같은 나무 · 같은 배경이라야 비교가 된다 (흰 용사는 잎 위와 줄기 위에서 대비가 달라, 다른 경로를 기준으로 쓰면 69 와 90 처럼 갈렸다).
## 그런 걸음이 없는 경로는 그 물체 전체에서 앞에 섰을 때(나무 그림 위 60% 이상)를 쓴다
func _judge_under(label: String, verdicts: Array[Dictionary]) -> void:
	var wide: Array[float] = []
	for v: Dictionary in verdicts:
		for row: Dictionary in v["rows"]:
			if float(row["depth"]) < -FRONT and float(row["cover"]) >= SEEN_COVER:
				wide.append(float(row["seen"]))
	for v: Dictionary in verdicts:
		var near: Array[float] = []
		for row: Dictionary in v["rows"]:
			var d := float(row["depth"])
			if d >= -0.5 and d < -FRONT and float(row["cover"]) >= 0.3:
				near.append(float(row["seen"]))
		var ref := near if not near.is_empty() else wide
		if ref.is_empty():
			continue
		ref.sort()
		var full := ref[ref.size() / 2]
		for row: Dictionary in v["rows"]:
			if float(row["depth"]) > UNDER_BACK and float(row["cover"]) >= UNDER_COVER and float(row["seen"]) > full * UNDER_MAX:
				(v["problems"] as Array).append("under: 뒤에서 가려졌는데 앞처럼 보임 %.1f > 앞 %.1f × %.2f — k=%d (깊이 %.2f · 앞뒤 %.2f, 옆 %.2f)" % [
						float(row["seen"]), full, UNDER_MAX, int(row["k"]), float(row["depth"]), float(row["back"]), float(row["x"])])
				if (v["problems"] as Array).size() == 1:
					_bad += 1
				GameLog.info("Verify", "%s/%s: %s" % [label, v["path"], (v["problems"] as Array).back()])
				break


func _neighbors(raw: PackedByteArray, x: int, y: int) -> int:
	var n := 0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var u := x + dx
			var v := y + dy
			if (dx != 0 or dy != 0) and u >= 0 and v >= 0 and u < _size.x and v < _size.y:
				n += raw[v * _size.x + u]
	return n


## 한 경로: 걸음마다 (용사 있음, 용사 숨김) 두 장을 찍어 잰다
func _walk(label: String, at: Vector3, path_name: String, from: Vector3, to: Vector3) -> void:
	var steps := maxi(1, roundi(from.distance_to(to) / STEP))
	var rows: Array[Dictionary] = []
	var strip: Array[Image] = []
	var shots: Array[PackedByteArray] = []
	for k: int in steps + 1:
		var spot := at + from.lerp(to, float(k) / float(steps))
		_hero.global_position = Vector3(spot.x, _battle._layout.height_at(Vector2(spot.x, spot.z)), spot.z)
		_hero.visible = true
		_battle._update_hero_reveal()
		var with := await _grab()
		_hero.visible = false
		_battle._update_hero_reveal()
		var without := await _grab()
		var row := _measure(with, without, _hero.global_position)
		row["around"] = _box(_hero.global_position, AROUND)
		row["body"] = _box(_hero.global_position, BODY)
		var view := _battle._cam.get_camera_transform().affine_inverse()
		row["depth"] = snappedf((view * at).z - (view * _hero.global_position).z, 0.01)
		row["k"] = k
		row["back"] = snappedf(at.z - spot.z, 0.01)
		row["x"] = snappedf(spot.x - at.x, 0.01)
		rows.append(row)
		shots.append(with)
		shots.append(without)
		if k % STRIP_EVERY == 0:
			strip.append(Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGB8, with))
	var verdict := _judge(rows)
	verdict["target"] = label
	verdict["path"] = path_name
	verdict["rows"] = rows
	_report.append(verdict)
	if not (verdict["problems"] as Array).is_empty():
		_bad += 1
	# 어긋난 걸음마다 (용사 있음 | 용사 숨김 | 차이 × 4) 그림 — 뛴 걸음은 바로 앞 걸음과 나란히
	for k: int in verdict["steps"]:
		var pair: Array[int] = [k]
		if k > 0:
			pair.push_front(k - 1)
		var parts: Array[Image] = []
		for j: int in pair:
			var with_img := Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGB8, shots[j * 2])
			_outline(with_img, rows[j]["around"] as Rect2i, Color(1.0, 0.2, 0.2))
			_outline(with_img, rows[j]["body"] as Rect2i, Color(0.2, 0.9, 1.0))
			parts.append(with_img)
			parts.append(Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGB8, shots[j * 2 + 1]))
			parts.append(_diff_image(shots[j * 2], shots[j * 2 + 1]))
		_save_strip(parts, "%s_%s_k%d.png" % [label, path_name, k])
	GameLog.info("Verify", "%s/%s: effect 최대 %.1f · 한 걸음 최대 %.1f · 문제 %s" % [label, path_name, verdict["effect_max"], verdict["jump_max"], verdict["problems"]])
	_save_strip(strip, "%s_%s.png" % [label, path_name])


## 증거 그림에 상자 테두리 (빨강 = 용사 둘레 상자: 이 안은 나무 변화로 세지 않는다, 하늘색 = 몸 상자)
func _outline(img: Image, box: Rect2i, color: Color) -> void:
	var r := box.intersection(Rect2i(Vector2i.ZERO, img.get_size() - Vector2i.ONE))
	for x: int in range(r.position.x, r.end.x + 1):
		img.set_pixel(x, r.position.y, color)
		img.set_pixel(x, r.end.y, color)
	for y: int in range(r.position.y, r.end.y + 1):
		img.set_pixel(r.position.x, y, color)
		img.set_pixel(r.end.x, y, color)


func _diff_image(a: PackedByteArray, b: PackedByteArray) -> Image:
	var out := PackedByteArray()
	out.resize(a.size())
	for j: int in a.size():
		out[j] = mini(255, absi(a[j] - b[j]) * 4)
	return Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGB8, out)


func _grab() -> PackedByteArray:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image().get_region(_region)
	img.resize(_size.x, _size.y, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	return img.get_data()


func _diff(a: PackedByteArray, b: PackedByteArray, i: int) -> int:
	var j := i * 3
	return (absi(a[j] - b[j]) + absi(a[j + 1] - b[j + 1]) + absi(a[j + 2] - b[j + 2])) / 3


## 용사 발 기준 상자(월드 카메라 평면) → 줄인 그림 좌표
func _box(feet: Vector3, box: Rect2) -> Rect2i:
	var cam := _battle._cam
	var right := cam.global_transform.basis.x
	var up := cam.global_transform.basis.y
	var a := cam.unproject_position(feet + right * box.position.x + up * box.end.y) * _px
	var b := cam.unproject_position(feet + right * box.end.x + up * box.position.y) * _px
	var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(_region.position)) / SHRINK
	var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) - Vector2(_region.position)) / SHRINK
	return Rect2i(Vector2i(lo.floor()), Vector2i((hi - lo).ceil()))


func _measure(with: PackedByteArray, without: PackedByteArray, feet: Vector3) -> Dictionary:
	var around := _box(feet, AROUND)
	var body := _box(feet, BODY)
	var tree_sum := 0
	var tree_n := 0
	var seen_sum := 0
	var seen_n := 0
	var body_n := 0
	for y: int in _size.y:
		var in_around_y := y >= around.position.y and y < around.end.y
		var in_body_y := y >= body.position.y and y < body.end.y
		for x: int in _size.x:
			var i := y * _size.x + x
			var in_body := in_body_y and x >= body.position.x and x < body.end.x
			if in_body:
				body_n += 1
			if _mask[i] == 0:
				continue
			if in_body:
				seen_sum += _diff(with, without, i)
				seen_n += 1
			elif not (in_around_y and x >= around.position.x and x < around.end.x):
				tree_sum += _diff(with, without, i)
				tree_n += 1
	return {
		"effect": snappedf(float(tree_sum) / maxf(1.0, float(tree_n)), 0.01),
		"outside": tree_n,
		"seen": snappedf(float(seen_sum) / maxf(1.0, float(seen_n)), 0.01),
		"cover": snappedf(float(seen_n) / maxf(1.0, float(body_n)), 0.01),
	}


## (1) clear · (2) jump · (3) seen. 경로마다 처음 어긋난 걸음을 하나씩 적는다
func _judge(rows: Array[Dictionary]) -> Dictionary:
	var lo := INF
	var hi := -INF
	for row: Dictionary in rows:
		if int(row["outside"]) >= OUTSIDE_MIN * _px.x * _px.y:
			lo = minf(lo, float(row["effect"]))
			hi = maxf(hi, float(row["effect"]))
	if hi < lo:
		lo = 0.0
		hi = 0.0
	var jump_cap := (hi - lo) * JUMP_SHARE + JUMP_FLOOR
	var clear_cap := _noise + CLEAR_MARGIN
	var problems: Array[String] = []
	var steps: Array[int] = []
	var jump_max := 0.0
	var last := -1
	for k: int in rows.size():
		var row := rows[k]
		var effect := float(row["effect"])
		var measured := int(row["outside"]) >= OUTSIDE_MIN * _px.x * _px.y
		var back := float(row["depth"])
		var cover := float(row["cover"])
		var where := "k=%d (깊이 %.2f · 앞뒤 %.2f, 옆 %.2f)" % [k, back, float(row["back"]), float(row["x"])]
		if measured and (cover < CLEAR_COVER or back < -FRONT) and effect > clear_cap and not _has(problems, "clear"):
			problems.append("clear: 가리지 않는데 나무가 바뀜 %.1f > %.1f — %s" % [effect, clear_cap, where])
			steps.append(k)
		if measured and last == k - 1 and k > 0:
			var jump := absf(effect - float(rows[k - 1]["effect"]))
			jump_max = maxf(jump_max, jump)
			if jump > jump_cap and not _has(problems, "jump"):
				problems.append("jump: 한 걸음에 %.1f 바뀜 > %.1f — %s" % [jump, jump_cap, where])
				steps.append(k)
		if measured:
			last = k
		if back > SEEN_BACK and cover >= SEEN_COVER and float(row["seen"]) < SEEN_MIN and not _has(problems, "seen"):
			problems.append("seen: 가려졌는데 용사가 안 비침 %.1f < %.1f — %s" % [float(row["seen"]), SEEN_MIN, where])
			steps.append(k)
	return { "effect_max": hi, "jump_max": snappedf(jump_max, 0.01), "jump_cap": snappedf(jump_cap, 0.01),
			"noise": snappedf(_noise, 0.01), "clear_cap": snappedf(clear_cap, 0.01), "problems": problems, "steps": steps }


func _has(problems: Array[String], key: String) -> bool:
	for p: String in problems:
		if p.begins_with(key):
			return true
	return false


func _save_strip(strip: Array[Image], file: String) -> void:
	# 한 줄로 이어 붙인다
	if strip.is_empty():
		return
	var out := Image.create(_size.x * strip.size(), _size.y, false, Image.FORMAT_RGB8)
	for i: int in strip.size():
		out.blit_rect(strip[i], Rect2i(Vector2i.ZERO, _size), Vector2i(_size.x * i, 0))
	out.save_png(_dir + file)


## 시작 자리에서 가까운 순서로, 둘레 2.5 안에 다른 나무가 없는 나무들 (MultiMesh 와 그 안의 번호)
func _lone_trees() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var view: MapView = null
	for child: Node in _battle._world.get_children():
		if child is MapView:
			view = child
	if view == null:
		return out
	var trees: Array[Vector3] = []
	for key: Vector2i in view._instances:
		if key.x == MapView.FOREST_SET and key.y in MapView.TREES:
			for t: Transform3D in view._instances[key]:
				trees.append(t.origin)
	var start := Vector2(_hero.global_position.x, _hero.global_position.z)
	trees.sort_custom(func(p: Vector3, q: Vector3) -> bool:
		return Vector2(p.x, p.z).distance_squared_to(start) < Vector2(q.x, q.z).distance_squared_to(start))
	for at: Vector3 in trees:
		var alone := true
		for other: Vector3 in trees:
			if other != at and Vector2(other.x, other.z).distance_to(Vector2(at.x, at.z)) < 2.5:
				alone = false
				break
		if not alone:
			continue
		for node: Node in _battle.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := node as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null:
				continue
			for i: int in mm.instance_count:
				if (mmi.global_transform * mm.get_instance_transform(i).origin).distance_to(at) < 0.01:
					out.append({ "mm": mm, "index": i, "at": at })
	return out
