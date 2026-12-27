## 전투 시작 리허설 무대: 폰은 그림이 처음 '그려지는' 순간 셰이더(파이프라인)를 준비하느라 50~250ms 멈춘다 (2026-12-17 S20+, 셰이더 캐시가 빈
## 첫 판: 첫 용사 공격 255ms · 처음 움직일 때 86 · 91ms — SpikeLog). 숨긴 물체는 그려지지 않아 준비도 안 된다. 그래서 맵 아래 멀리(AT)에 작은 무대를 두고
## 그곳만 비추는 작은 화면(SubViewport — 같은 3D 세계라 조명 · 안개 상태도 같다)을 FRAMES 프레임 그려, 전투에서 처음 쓸 효과의 준비를 시작 때 끝낸다.
## 플레이어 화면에는 나오지 않는다. 그동안 소리는 끄고, 끝나면 옮겨 온 것을 제자리 · 숨김으로 돌리고 스스로 지운다. docs/PERFORMANCE.md
class_name RehearsalStage
extends Node

const AT := Vector3(0.0, -400.0, 0.0)
const FRAMES := 8
const VIEW_SIZE := Vector2i(160, 160)
const MASTER_BUS := &"Master"

var _left := FRAMES
var _acts: Array[Callable] = []
var _views: Array[SubViewport] = []
var _looking := false
var _undo: Array[Callable] = []
var _viewport: SubViewport


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_views.append(_viewport)
	var cam := Camera3D.new()
	_viewport.add_child(cam)
	add_child(_viewport)
	cam.position = AT + Vector3(0.0, 6.0, 7.0)
	cam.look_at(AT + Vector3(0.0, 0.8, 0.0))
	cam.current = true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MASTER_BUS), true)


## 맵 전체를 위에서 덮는 두 번째 작은 화면 (직교 카메라, 전투 카메라와 같은 방향): 카메라가 처음 가는 구역의 바닥 사본 · 물 · 소품 ·
## 관문 셰이더도 시작 때 준비한다 (2026-12-17 S20+ 첫 판 50초쯤 사건 없이 셰이더 준비 두 번 47 · 61ms — 자동 전투에서 처음 보는 구역).
## center = 맵 가운데, half = 바닥이 덮는 범위의 절반 (MapView.extent_of), look = 전투 카메라가 대상에서 떨어진 방향
func survey(center: Vector3, half: Vector2, look: Vector3) -> void:
	var view := SubViewport.new()
	view.size = VIEW_SIZE
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_views.append(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(half.x, half.y) * 2.6
	cam.far = 2000.0
	view.add_child(cam)
	add_child(view)
	cam.position = center + look.normalized() * 600.0
	cam.look_at(center)
	cam.current = true


## 숨겨 둔 노드(덱 타워 받침대 등)를 리허설 동안 무대로 옮겨 보이게 한다 — 끝나면 제자리 · 원래 보임으로
func borrow(node: Node3D) -> void:
	var home := node.global_transform
	var shown := node.visible
	node.global_position = AT
	node.visible = true
	_undo.append(func() -> void:
		if is_instance_valid(node):
			node.global_transform = home
			node.visible = shown)


## 리허설 동안만 무대에 두는 노드 (끝나면 지운다)
func place(node: Node3D, parent: Node, offset := Vector3.ZERO) -> void:
	parent.add_child(node)
	node.global_position = AT + offset
	_undo.append(func() -> void:
		if is_instance_valid(node):
			node.queue_free())


func _process(_delta: float) -> void:
	if not _looking:
		return
	_left -= 1
	if _left > 0:
		return
	for undo: Callable in _undo:
		undo.call()
	_undo.clear()
	queue_free()


## 소리는 처음 값이 아니라 지금 설정대로 되돌린다: 리허설 사이에 창을 떠났다 돌아왔거나, 다 끝나기 전에 전투를 떠나도 조용한 채로 남지 않는다
func _exit_tree() -> void:
	SoundMix.apply()


## 처음 쓰는 효과의 셰이더 준비를 전투 시작으로 (RehearsalStage): 덱 타워 발사 · 몬스터 그림 두 상태 · 치명타 · 처치 · 기술 · 용사 탄.
## 폰에서는 처음 그릴 때 효과마다 50~250ms 멈췄다. 화면이 없는 실행(헤드리스 테스트)에서는 그릴 것이 없어 null.
## 한꺼번에 띄우면 그 한 프레임이 0.9초가 되어 로딩 화면이 멈춘다 (아이폰 16 Pro 첫 판) → 할 일을 줄 세워 두고, 부르는 쪽이 한 프레임에 하나씩 step() 한다
static func plan(battle: Battle) -> RehearsalStage:
	if DisplayServer.get_name() == "headless" or battle._players.is_empty():
		return null
	var stage := RehearsalStage.new()
	stage.process_mode = Node.PROCESS_MODE_ALWAYS
	battle.add_child(stage)
	var aim := AT + Vector3(1.5, 0.0, 0.0)
	var fx := battle._fx
	fx.process_mode = Node.PROCESS_MODE_ALWAYS
	stage._undo.append(func() -> void:
		if is_instance_valid(fx):
			fx.process_mode = Node.PROCESS_MODE_INHERIT)
	stage._acts.append(func() -> void: stage.survey(Vector3.ZERO, MapView.extent_of(battle._layout), battle._cam_offset))
	if battle._warm_towers != null:
		var marker := Node3D.new()
		stage._acts.append(func() -> void:
			stage.borrow(battle._warm_towers)
			stage.place(marker, battle._world, aim - AT))
		for tower: Node in battle._warm_towers.get_children():
			stage._acts.append(func() -> void: (tower as Tower).rehearse(aim, marker))
	var ids := battle._wave_monster_ids()
	var first := GameDB.FROST.sprite(battle.stage_id, str(ids[0])) if not ids.is_empty() else ""
	stage._acts.append(func() -> void:
		for alpha: float in [1.0, 0.5]:
			var sprite := SpriteVisual.create(first, 1.0) if first != "" else null
			if sprite != null:
				sprite.set_alpha(alpha)
				stage.place(sprite, battle._world, Vector3(-1.0 - alpha, 0.0, 0.0)))
	stage._acts.append(func() -> void: fx.rehearse(aim, first))
	for skill: String in battle._skills.skill_ids() if battle._skills != null else []:
		stage._acts.append(func() -> void: fx.rehearse_skill(aim, skill))
	var hero: Player = battle._players[0]
	stage._acts.append(func() -> void:
		hero.rehearse_shot(aim)
		if hero._sprite != null and hero._sprite.swings_whole():
			var double := HeroRig.create(hero.class_id, "", 1.0)
			stage.place(double, battle._world, Vector3(1.0, 0.0, 0.0))
			double.attack(0.12, Vector2.RIGHT))
	return stage


## 전환 화면 없이 바로 연 전투(도구 · 시험)는 나눌 프레임이 없어 한꺼번에
static func at_once(battle: Battle) -> void:
	var stage := plan(battle)
	while stage != null and stage.step():
		pass
	if stage != null:
		stage.unveil()


## 다음 하나를 띄운다. 다 띄웠으면 false
func step() -> bool:
	if _acts.is_empty():
		return false
	(_acts.pop_front() as Callable).call()
	_left = FRAMES
	return true


## 이제 그린다. 그 전까지는 띄우기만 해서 엔진이 뒤에서 준비하게 둔다 (ScoutView)
func unveil() -> void:
	_looking = true
	_left = FRAMES
	for view: SubViewport in _views:
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## 띄운 것이 다 그려지고 치워졌나
func over() -> bool:
	return _acts.is_empty() and _left <= 0
