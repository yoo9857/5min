## 무한 모드 「긴 밤」의 진행 (Battle 이 매 프레임 tick 한다, docs/DESIGN_ENDLESS.md): 고리 · 시공의 틈 · 밤의 적응 · 변이.
##   고리: ring_sec 마다 다음 고리의 시간표를 스포너에 미리 넣고, 태어나는 몸마다 방어력 · 공격 · 변이를 입힌다 (NightWard)
##   틈: 땅이 갈라진다(omen) → 열리며 그 시대의 무리가 쏟아지고 문지기가 틈을 지킨다(window) → 쓰러뜨리면 닫히고 보상, 놓치면 변이가 새겨진다
##   적응: 몇 고리마다 가장 많이 맞은 방식에 익숙해진다. 다른 방식을 섞으면 풀린다
## 화면은 모른다: 일어난 일은 Events 로만 알린다 (NightRift · NightDial · NightStrip 이 듣는다).
class_name NightWatch
extends Node

const Record := preload("res://game/battle/night_record.gd")
enum Phase { OMEN, OPEN, SHUT, GONE }

const LOOK := preload("res://game/battle/night_rift.gd")
const DIAL := preload("res://game/battle/night_dial.gd")
const GAZE := preload("res://game/battle/night_gaze.gd")
const STREAM := preload("res://game/battle/night_stream.gd")
## 몇 고리 앞의 종까지 미리 읽나
const LOOKAHEAD := 4
## 틈에서 태어난 몸이 그 빛에 물드는 몫 (무리 · 문지기)
const STEEP := Vector2(0.34, 0.20)
## 마물은 틈의 판 · 조각 · 숨보다 나중에 그린다: 나타나고 쓰러지며 흐려지는 동안 뒤의 틈에 묻혀 반쪽만 보이거나 갑자기 튀어나왔다
const BEFORE_RIFT := LOOK.FRONT + 3
## 한 프레임에 갈라져 나오는 몸의 수 (한꺼번에 쓰러져도 프레임이 튀지 않게)
const SHARDS_A_FRAME := 4
## 조각이 맞물린 뒤 보상(보급 카드 창)까지의 초: 닫히는 장면을 창이 가리지 않게
const REWARD_LAG := 0.75
## 마지막 일격에 화면이 멎는 실제 시간(초)
const STOP_SEC := 0.11
## 화면이 틈 쪽으로 기우는 몫, 기울기 시작하는 · 다 기우는 거리(칸), 틈의 밑동에서 겨누는 자리까지
const LEAN := 0.5
const LEAN_FAR := 12.0
const LEAN_NEAR := 6.0
const LEAN_UP := Vector2(0.0, -1.6)
## 문지기가 서는 자리: 틈의 앞 (카메라 쪽이라 틈이 가려지지 않는다)
const GUARD_AT := Vector3(0.6, 0.0, 3.1)

var ward := NightWard.new()
## 지금 열려 있거나 열리는 틈: { world, gate, at, phase, left, keeper, seen, look }
var rifts: Array[Dictionary] = []
var sealed := 0
var missed := 0
## 이번 주 번호 (EndlessPlan.week_of). 시험 · 측정에서 바꾼다
var week := EndlessPlan.this_week()
var record: Record
var gaze: GAZE
var _battle: Battle
var _slots: Array[String] = []
var _pending: Array[Dictionary] = []
var _tally: Dictionary[String, float] = {}
var _cfg: Dictionary = GameDB.bal("endless.rift", {})
var _dial: DIAL
var _stream: STREAM
## 그림을 읽었거나 맡긴 종
var _asked: Array[String] = []


func _init(battle: Battle) -> void:
	_battle = battle
	name = "NightWatch"
	gaze = GAZE.new(battle.shade)
	record = Record.new(battle)
	add_child(record)
	_slots = battle._layout.rift_ids()
	for ring: int in [1, 2]:
		_pending.append_array(EndlessPlan.rifts(ring, week, _slots.size()))
	LOOK.GLASS.panes()
	_stream = STREAM.new()
	add_child(_stream)
	_asked.append_array(EndlessPlan.faces(week, _slots.size(), EndlessPlan.EARLY_RINGS))
	_foresee(1, 1 + LOOKAHEAD)
	if battle._layout.dial_radius != Vector2.ZERO:
		_dial = DIAL.new()
		battle._world.add_child(_dial)
		_dial.build(battle._layout)


func _exit_tree() -> void:
	LOOK.GLASS.release()


## 이번 주의 밤에 나오는 종들, 처음 나오는 차례로
static func faces() -> Array[String]:
	return EndlessPlan.faces(EndlessPlan.this_week(), EndlessPlan.SLOTS)


## 그 가운데 로딩 화면에서 읽는 수
static func early_faces() -> int:
	return EndlessPlan.faces(EndlessPlan.this_week(), EndlessPlan.SLOTS, EndlessPlan.EARLY_RINGS).size()


## 스포너가 세운 몸마다 부른다. entry 에 born(틈의 시대)이 있으면 그 빛에 물든다
func dress(m: Monster, entry: Dictionary) -> void:
	ward.dress(m, int(entry.get("ring", _battle.ring)))
	m.draw_after(BEFORE_RIFT)
	if not m.damage_applied.is_connected(_count):
		m.damage_applied.connect(_count)
	var world: Dictionary = entry.get("born", {})
	if not world.is_empty():
		m.steep(Color(str(world["color"])), STEEP.x)


## 어떤 방식에 많이 맞았나 (기술은 방식이 없어 세지 않는다)
func _count(source: Node, _id: String, applied: float, _rolled: float) -> void:
	var strike := ""
	if source is Tower:
		strike = (source as Tower)._strike
	elif source is Projectile:
		strike = (source as Projectile).strike
	if strike != "":
		_tally[strike] = float(_tally.get(strike, 0.0)) + applied


func tick(delta: float) -> void:
	var elapsed := _battle.elapsed
	ward.clock = elapsed
	var now := EndlessPlan.ring_at(elapsed)
	if now > _battle.ring:
		_battle.ring = now
		_battle._spawner.append(EndlessPlan.entries(now + 1))
		_pending.append_array(EndlessPlan.rifts(now + 1, week, _slots.size()))
		Events.ring_started.emit(now)
		_adapt(now)
		_foresee(now + LOOKAHEAD, now + LOOKAHEAD)
	var cycle := EndlessPlan.ring_sec() * float(MagicCircle.RINGS)
	_battle._circle.set_charge(minf(Battle.ENDLESS_CHARGE_MAX, fmod(elapsed, cycle) / cycle))
	Events.endless_changed.emit(elapsed, now, EndlessPlan.ring_left(elapsed))
	if _dial != null:
		_dial.turn(1.0 - EndlessPlan.ring_left(elapsed) / EndlessPlan.ring_sec())
	while not _pending.is_empty() and elapsed >= float(_pending[0]["at"]) - float(_cfg.get("omen_sec", 4.0)):
		_stir(_pending.pop_front())
	gaze.tick(delta, _battle._cam)
	for rift: Dictionary in rifts:
		_advance(rift, delta)
	rifts = rifts.filter(func(r: Dictionary) -> bool: return r["phase"] != Phase.GONE)
	for shard: Dictionary in ward.shards.slice(0, SHARDS_A_FRAME):
		_split(shard)
	ward.shards = ward.shards.slice(SHARDS_A_FRAME)


## 다가올 고리들에 나올 종의 그림만 뒤에서 읽어 둔다: 서른다섯 종을 다 들고 시작하면 일찍 끝나는 판까지 무거워진다
func _foresee(from: int, upto: int) -> void:
	var fresh: Array[String] = []
	for id: String in EndlessPlan.faces(week, _slots.size(), upto, from):
		if not _asked.has(id):
			_asked.append(id)
			fresh.append(GameDB.FROST.sprite("", id))
	if not fresh.is_empty():
		_stream.want(fresh)


func _adapt(ring: int) -> void:
	if (ring - 1) % maxi(1, int(GameDB.bal("endless.adapt.every", 1))) != 0:
		return
	var fresh := ward.learn(_tally)
	_tally.clear()
	if fresh != "":
		Events.night_hardened.emit(fresh, ward.hard[fresh])


## 땅이 갈라지기 시작한다
func _stir(plan: Dictionary) -> void:
	var gate := _slots[int(plan["slot"])]
	var lead := maxf(0.0, float(plan["at"]) - _battle.elapsed)
	var look := LOOK.new()
	_battle._world.add_child(look)
	look.build(_battle._layout, gate, plan["world"], lead)
	var spot := look.position
	look.cracked.connect(func(share: float) -> void: Events.rift_cracked.emit(spot, share))
	look.strained.connect(_strain.bind(spot))
	look.trod.connect(func(near: float) -> void:
		Events.rift_trod.emit(spot, near)
		Events.ground_shook.emit(spot, 0.22 * near))
	rifts.append({ "world": plan["world"], "gate": gate, "at": plan["at"], "phase": Phase.OMEN, "left": 0.0, "keeper": null, "look": look })
	Events.rift_stirred.emit(plan["world"], gate, lead)
	Events.rift_struck.emit(spot)
	_shake(rifts.back(), 0.5, 0.35)
	_flash(rifts.back(), 1.2)
	_look_at(rifts.back(), 0.45, 0.05, 0.40)
	_feel(rifts.back(), "strike")


## 열리기 직전, 안에서 밀어낸다: 땅이 울리고 눈이 모이기 시작한다
func _strain(spot: Vector3) -> void:
	Events.rift_strained.emit(spot)
	Events.ground_shook.emit(spot, 0.4)
	var cam := _battle._cam
	if cam != null and cam.is_inside_tree() and cam.is_position_in_frustum(spot + Vector3.UP * 2.0):
		gaze.watch(spot + Vector3.UP * LOOK.HEART, 0.8, 0.08, 0.45)


func _advance(rift: Dictionary, delta: float) -> void:
	if rift["phase"] == Phase.OMEN:
		if _battle.elapsed >= float(rift["at"]):
			_open(rift)
		return
	rift["left"] = float(rift["left"]) - delta
	if rift["phase"] == Phase.SHUT:
		_shut(rift)
		return
	var window := float(_cfg.get("window_sec", 30.0))
	(rift["look"] as LOOK).burn(clampf(float(rift["left"]) / window, 0.0, 1.0))
	var keeper: Variant = rift["keeper"]
	if keeper == null:
		if window - float(rift["left"]) >= float(_cfg.get("keeper_sec", 0.0)):
			_call_keeper(rift)
	elif not is_instance_valid(keeper) or not (keeper as Monster).is_alive() or int(rift["seen"]) != (keeper as Monster).lives:
		_seal(rift)
		return
	if float(rift["left"]) <= 0.0:
		_lose(rift)


## 무리는 문지기가 나온 다음에 따라 나온다: 앞서 나오면 걸어 나오는 문지기와 한자리에 포개진다
func _open(rift: Dictionary) -> void:
	var world: Dictionary = rift["world"]
	rift["phase"] = Phase.OPEN
	rift["left"] = float(_cfg.get("window_sec", 30.0))
	var look := rift["look"] as LOOK
	look.open()
	var walk_sec := float(_cfg.get("keeper_sec", 1.0))
	var body := GameDB.keeper_def(str(world["keeper"]))
	look.walk_out(SpriteVisual.frames_of(GameDB.FROST.sprite("", str(world["keeper"]))), walk_sec,
			Monster.stature(float(body.get("radius", 0.5)), float(body.get("size", 1.0))) * float(world["keeper_size"]), _dyed(world))
	_shake(rift, 0.75, 0.6)
	_flash(rift, 2.4)
	_look_at(rift, walk_sec + 0.5, 0.17, 0.62)
	_feel(rift, "burst")
	var from := _battle.elapsed + walk_sec
	var rows: Array[Dictionary] = []
	for key: String in ["first", "second"]:
		rows.append({ "start": from + (0.3 if key == "first" else 1.6), "end": from + float(_cfg.get("wave_sec", 20.0)), "monster": str(world[key]),
				"interval": float(_cfg.get(key, 3.0)), "count": 1, "gate": rift["gate"], "hp": EndlessPlan.hp_mul(_battle.ring) * float(_cfg.get("hp", 1.0)),
				"rate": EndlessPlan.rate_mul(_battle.ring), "ring": _battle.ring, "born": world, "silent": true })
	_battle._spawner.append(rows)
	Events.rift_opened.emit(world, rift["gate"], rift["left"])


func _place(rift: Dictionary) -> Vector3:
	var at := _battle._layout.gate_position(rift["gate"])
	return Vector3(at.x, _battle._layout.height_at(at), at.y)


## 틈이 열리고 닫히는 순간 그 시대의 빛이 전장을 스친다. size = 빛의 크기(칸)
## 틈은 카메라를 보고 선 판이라, 화면에서의 높이로 올린다
func _flash(rift: Dictionary, size: float) -> void:
	var up := _battle._cam.global_basis.y if _battle._cam != null and _battle._cam.is_inside_tree() else Vector3.UP
	_battle._fx.skill_fx.flash(_place(rift) + up * LOOK.HEART, Color(str(rift["world"]["color"])), size)


## 문지기가 틈에서 걸어 나와 그 앞을 지킨다. 상한이 차 있으면 다음 프레임에 다시 부른다
func _call_keeper(rift: Dictionary) -> void:
	var world: Dictionary = rift["world"]
	var m := _battle._spawner.call_one({ "monster": str(world["keeper"]), "hp": EndlessPlan.hp_mul(_battle.ring) * EndlessPlan.keeper_mul(_battle.ring) * float(world["keeper_hp"]),
			"ring": _battle.ring, "born": world, "main_road": true, "keeper": true }, _battle.elapsed, rift["gate"])
	if m == null:
		return
	m.carry_on(_place(rift), (rift["look"] as LOOK).pace)
	m.steep(Color(str(world["color"])), STEEP.y)
	m.grow(float(world["keeper_size"]))
	var post := m.global_position + GUARD_AT
	post.y = _battle._layout.height_at(Vector2(post.x, post.z))
	m.stand_guard(post, float(rift["left"]))
	m.sink_into(_place(rift), LOOK.HEART)
	(rift["look"] as LOOK).arrived()
	_shake(rift, 0.8, 0.0)
	Events.rift_guarded.emit(post)
	rift["keeper"] = m
	rift["seen"] = m.lives


## 문지기가 물든 색 (Monster.steep 과 같은 식)
func _dyed(world: Dictionary) -> Color:
	return SpriteVisual.world_grade().lerp(Color(str(world["color"])) * 1.12, STEEP.y)


## 그 고리에서 틈 하나를 닫으면 받는 골드
static func seal_gold(ring: int) -> int:
	return int(GameDB.bal("endless.rift.gold", 0)) + int(GameDB.bal("endless.rift.gold_ring", 0)) * ring


## 문지기의 남은 체력 비율 (아직 안 나왔으면 1)
static func keeper_ratio(rift: Dictionary) -> float:
	var keeper: Variant = rift["keeper"]
	if keeper == null or not is_instance_valid(keeper):
		return 1.0
	return clampf((keeper as Monster).hp / maxf(1.0, (keeper as Monster).max_hp), 0.0, 1.0)


## 땅이 울린다: 가까이서 볼수록 화면과 손에 크게 온다 (BattleFx · 진동). pull_in = 화면이 틈 쪽으로 당겨지는 몫
func _shake(rift: Dictionary, force: float, pull_in: float) -> void:
	Events.ground_shook.emit(_place(rift), force)
	if pull_in > 0.0 and _in_sight(rift):
		_battle._fx.kick.draw_in(pull_in)


## 틈이 눈앞이면 손에도 온다 (balance.json buzz)
func _feel(rift: Dictionary, what: String) -> void:
	if _in_sight(rift):
		Buzz.mark(what)


## 틈이 눈앞이면 눈이 거기로 모인다
func _look_at(rift: Dictionary, sec: float, close: float, dark: float, at_once := false) -> void:
	if _in_sight(rift):
		gaze.watch(_place(rift) + Vector3.UP * LOOK.HEART, sec, close, dark, at_once)


func _in_sight(rift: Dictionary) -> bool:
	var cam := _battle._cam
	return cam != null and cam.is_inside_tree() and cam.is_position_in_frustum(_place(rift) + Vector3.UP * 2.0)


## 문지기가 쓰러졌다: 한순간 멎고, 흩어진 조각이 날아와 맞물린다 (SLAM_SEC 뒤 _slam, 그 뒤 보상)
func _seal(rift: Dictionary) -> void:
	rift["phase"] = Phase.SHUT
	rift["left"] = LOOK.SLAM_SEC
	rift["slammed"] = false
	sealed += 1
	rift["hero"] = _nearest(rift)
	(rift["look"] as LOOK).collapse(true, rift["hero"])
	Events.rift_drawn.emit(_place(rift))
	if _in_sight(rift):
		_battle.hit_stop.hold(STOP_SEC)
		_look_at(rift, LOOK.SLAM_SEC, 0.13, 0.78, true)
		_battle._fx.kick.draw_in(0.8)


## 틈에 가장 가까이 서 있는 용사 (빛이 날아갈 곳). 모두 쓰러져 있으면 없음
func _nearest(rift: Dictionary) -> Node3D:
	var best: Node3D = null
	var spot := _place(rift)
	for p: Player in _battle._players:
		if not p.downed and (best == null or p.global_position.distance_to(spot) < best.global_position.distance_to(spot)):
			best = p
	return best


func _shut(rift: Dictionary) -> void:
	if float(rift["left"]) > 0.0:
		return
	if not bool(rift["slammed"]):
		rift["slammed"] = true
		_feel(rift, "burst")
		rift["left"] = REWARD_LAG
		_slam(rift)
		return
	rift["phase"] = Phase.GONE
	var hero: Variant = rift["hero"]
	if hero != null and is_instance_valid(hero):
		_battle._fx.skill_fx.flash((hero as Node3D).global_position + Vector3.UP * 0.8, Color(str(rift["world"]["color"])), 1.7)
	_battle.reward_rift(seal_gold(_battle.ring), int(_cfg.get("cards", 0)))


## 방금 쓰러진 몸이 틈의 문지기인가. 보스 역할의 문지기(종탑 · 기사단장)도 보스의 보급 대신 닫은 틈의 보상을 받는다
func was_keeper(id: String) -> bool:
	for rift: Dictionary in rifts:
		var keeper: Variant = rift["keeper"]
		if rift["phase"] == Phase.OPEN and keeper != null and is_instance_valid(keeper) and (keeper as Monster).monster_id == id and not (keeper as Monster).is_alive():
			return true
	return false


## 틈이 가까우면 화면이 그쪽으로 기운다: 높이 솟은 틈과 문지기가 화면 위로 잘리지 않게. 용사의 자리에서 더할 만큼
func lean(hero: Vector2) -> Vector2:
	var best := Vector2.ZERO
	for rift: Dictionary in rifts:
		var at := _battle._layout.gate_position(rift["gate"])
		var near := smoothstep(LEAN_FAR, LEAN_NEAR, at.distance_to(hero))
		var pull := (at + LEAN_UP - hero) * LEAN * near
		if pull.length() > best.length():
			best = pull
	return best + Vector2(0.0, -8.0) * (1.0 - gaze.distance())


## 조각이 맞물렸다: 충격파 · 수호석의 회복, 같은 변이가 새겨져 있었다면 하나 아문다
func _slam(rift: Dictionary) -> void:
	var world: Dictionary = rift["world"]
	_battle._circle.heal(_battle._circle.max_hp * float(_cfg.get("heal", 0.0)))
	_flash(rift, 4.0)
	_shake(rift, 1.0, 0.0)
	var center := _place(rift)
	for m: Monster in Foes.within(get_tree(), center, float(_cfg.get("blast_radius", 0.0))):
		if not m.is_boss():
			m.take_damage(m.max_hp * float(_cfg.get("blast_share", 0.0)) / NightWard.soak(m.armor), null, false, Color(str(world["color"])), center, 1.6, &"holy")
			m.apply_slow(0.5, 2.5)
	Events.rift_closed.emit(world, rift["gate"], true)
	var id := str(world["trait"])
	if ward.scars.has(id):
		_scar(world, ward.scars[id] - 1)


## 시간이 다했다: 틈은 상처만 남기고 사라지고, 그 시대의 버릇이 이 밤의 모든 마물에게 새겨진다. 문지기는 수호석으로 걸어온다
func _lose(rift: Dictionary) -> void:
	rift["phase"] = Phase.GONE
	missed += 1
	var world: Dictionary = rift["world"]
	(rift["look"] as LOOK).collapse(false)
	var keeper: Variant = rift["keeper"]
	if keeper != null and is_instance_valid(keeper):
		(keeper as Monster).sink_into(Vector3.INF)
	Events.rift_closed.emit(world, rift["gate"], false)
	_scar(world, int(ward.scars.get(str(world["trait"]), 0)) + 1)


func _scar(world: Dictionary, stacks: int) -> void:
	ward.scar(str(world["trait"]), stacks)
	if _dial != null:
		_dial.scar(GameDB.endless_rifts.find(world), Color(str(world["color"])), stacks)
	Events.night_scarred.emit(world, stacks)


func _split(shard: Dictionary) -> void:
	for i: int in int(ward.trait_value("split", "count")):
		var m := _battle._spawner.spawn_shard(shard)
		if m == null:
			return
		m.ward = ward
		m.armor = float(shard["armor"])
		m.fury = float(shard["fury"])
		m.grow(ward.trait_value("split", "size"))
		if shard["aura"] != Color.WHITE:
			m.steep(shard["aura"], STEEP.x)
		m.draw_after(BEFORE_RIFT)
		m.global_position += Vector3(0.45 if i % 2 == 0 else -0.45, 0.0, 0.2 * i)
