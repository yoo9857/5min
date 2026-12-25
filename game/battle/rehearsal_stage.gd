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
var _undo: Array[Callable] = []
var _viewport: SubViewport
var _bus := -1
var _bus_was_muted := false


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	_viewport.add_child(cam)
	add_child(_viewport)
	cam.position = AT + Vector3(0.0, 6.0, 7.0)
	cam.look_at(AT + Vector3(0.0, 0.8, 0.0))
	cam.current = true
	_bus = AudioServer.get_bus_index(MASTER_BUS)
	_bus_was_muted = AudioServer.is_bus_mute(_bus)
	AudioServer.set_bus_mute(_bus, true)


## 맵 전체를 위에서 덮는 두 번째 작은 화면 (직교 카메라, 전투 카메라와 같은 방향): 카메라가 처음 가는 구역의 바닥 사본 · 물 · 소품 ·
## 관문 셰이더도 시작 때 준비한다 (2026-12-17 S20+ 첫 판 50초쯤 사건 없이 셰이더 준비 두 번 47 · 61ms — 자동 전투에서 처음 보는 구역).
## center = 맵 가운데, half = 바닥이 덮는 범위의 절반 (MapView.extent_of), look = 전투 카메라가 대상에서 떨어진 방향
func survey(center: Vector3, half: Vector2, look: Vector3) -> void:
	var view := SubViewport.new()
	view.size = VIEW_SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	_left -= 1
	if _left > 0:
		return
	for undo: Callable in _undo:
		undo.call()
	_undo.clear()
	AudioServer.set_bus_mute(_bus, _bus_was_muted)
	queue_free()


## 처음 쓰는 효과의 셰이더 준비를 전투 시작으로 (RehearsalStage): 덱 타워 발사 · 몬스터 그림 두 상태 · 치명타 · 처치 · 기술 · 용사 탄.
## 폰에서는 처음 그릴 때 효과마다 50~250ms 멈췄다. 화면이 없는 실행(헤드리스 테스트)에서는 그릴 것이 없어 건너뛴다
static func prepare(battle: Battle) -> void:
	if DisplayServer.get_name() == "headless" or battle._players.is_empty():
		return
	var stage := RehearsalStage.new()
	battle.add_child(stage)
	stage.survey(Vector3.ZERO, MapView.extent_of(battle._layout), battle._cam_offset)
	var aim := RehearsalStage.AT + Vector3(1.5, 0.0, 0.0)
	if battle._warm_towers != null:
		stage.borrow(battle._warm_towers)
		var marker := Node3D.new()
		stage.place(marker, battle._world, aim - RehearsalStage.AT)
		for tower: Node in battle._warm_towers.get_children():
			(tower as Tower).rehearse(aim, marker)
	var ids := battle._wave_monster_ids()
	var first := GameDB.FROST.sprite(battle.stage_id,str(ids[0])) if not ids.is_empty() else ""
	for alpha: float in [1.0, 0.5]:
		var sprite := SpriteVisual.create(first, 1.0) if first != "" else null
		if sprite != null:
			sprite.set_alpha(alpha)
			stage.place(sprite, battle._world, Vector3(-1.0 - alpha, 0.0, 0.0))
	var skills: Array[String] = battle._skills.skill_ids() if battle._skills != null else []
	battle._fx.rehearse(aim, first, skills[0] if not skills.is_empty() else "")
	for i: int in range(1, skills.size()):
		battle._fx.rehearse(aim, first, skills[i])
	var hero: Player = battle._players[0]
	hero.rehearse_shot(aim)
	if hero._sprite != null and hero._sprite.swings_whole():
		var double := HeroRig.create(hero.class_id, "", 1.0)
		stage.place(double, battle._world, Vector3(1.0, 0.0, 0.0))
		double.attack(0.12, Vector2.RIGHT)
