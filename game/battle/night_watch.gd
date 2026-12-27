## 무한 모드 「긴 밤」의 진행 (Battle 이 매 프레임 tick 한다, docs/DESIGN_ENDLESS.md): 고리 · 시공의 틈 · 밤의 적응 · 변이.
##   고리: ring_sec 마다 다음 고리의 시간표를 스포너에 미리 넣고, 태어나는 몸마다 방어력 · 공격 · 변이를 입힌다 (NightWard)
##   틈: 땅이 갈라진다(omen) → 열리며 그 시대의 무리가 쏟아지고 문지기가 틈을 지킨다(window) → 쓰러뜨리면 닫히고 보상, 놓치면 변이가 새겨진다
##   적응: 몇 고리마다 가장 많이 맞은 방식에 익숙해진다. 다른 방식을 섞으면 풀린다
## 화면은 모른다: 일어난 일은 Events 로만 알린다 (NightRift · NightDial · NightStrip 이 듣는다).
class_name NightWatch
extends Node

const Record := preload("res://game/battle/night_record.gd")
enum Phase { OMEN, OPEN, GONE }

const LOOK := preload("res://game/battle/night_rift.gd")
const DIAL := preload("res://game/battle/night_dial.gd")
const STREAM := preload("res://game/battle/night_stream.gd")
## 틈에서 태어난 몸이 그 빛에 물드는 몫 (무리 · 문지기)
const STEEP := Vector2(0.34, 0.5)
## 한 프레임에 갈라져 나오는 몸의 수 (한꺼번에 쓰러져도 프레임이 튀지 않게)
const SHARDS_A_FRAME := 4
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
var _battle: Battle
var _slots: Array[String] = []
var _pending: Array[Dictionary] = []
var _tally: Dictionary[String, float] = {}
var _cfg: Dictionary = GameDB.bal("endless.rift", {})
var _dial: DIAL
var _stream: STREAM


func _init(battle: Battle) -> void:
	_battle = battle
	name = "NightWatch"
	record = Record.new(battle)
	add_child(record)
	_slots = battle._layout.rift_ids()
	for ring: int in [1, 2]:
		_pending.append_array(EndlessPlan.rifts(ring, week, _slots.size()))
	_stream = STREAM.new()
	add_child(_stream)
	var later: Array[String] = []
	for id: String in faces().slice(early_faces()):
		later.append(GameDB.FROST.sprite("", id))
	_stream.want(later)
	if battle._layout.dial_radius != Vector2.ZERO:
		_dial = DIAL.new()
		battle._world.add_child(_dial)
		_dial.build(battle._layout)


## 이번 주의 밤에 나오는 종들, 처음 나오는 차례로
static func faces() -> Array[String]:
	return EndlessPlan.faces(EndlessPlan.this_week(), EndlessPlan.SLOTS)


## 그 가운데 로딩 화면에서 읽는 수
static func early_faces() -> int:
	return EndlessPlan.faces(EndlessPlan.this_week(), EndlessPlan.SLOTS, EndlessPlan.EARLY_RINGS).size()


## 스포너가 세운 몸마다 부른다. entry 에 born(틈의 시대)이 있으면 그 빛에 물든다
func dress(m: Monster, entry: Dictionary) -> void:
	ward.dress(m, int(entry.get("ring", _battle.ring)))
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
	var cycle := EndlessPlan.ring_sec() * float(MagicCircle.RINGS)
	_battle._circle.set_charge(minf(Battle.ENDLESS_CHARGE_MAX, fmod(elapsed, cycle) / cycle))
	Events.endless_changed.emit(elapsed, now, EndlessPlan.ring_left(elapsed))
	if _dial != null:
		_dial.turn(1.0 - EndlessPlan.ring_left(elapsed) / EndlessPlan.ring_sec())
	while not _pending.is_empty() and elapsed >= float(_pending[0]["at"]) - float(_cfg.get("omen_sec", 4.0)):
		_stir(_pending.pop_front())
	for rift: Dictionary in rifts:
		_advance(rift, delta)
	rifts = rifts.filter(func(r: Dictionary) -> bool: return r["phase"] != Phase.GONE)
	for shard: Dictionary in ward.shards.slice(0, SHARDS_A_FRAME):
		_split(shard)
	ward.shards = ward.shards.slice(SHARDS_A_FRAME)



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
	rifts.append({ "world": plan["world"], "gate": gate, "at": plan["at"], "phase": Phase.OMEN, "left": 0.0, "keeper": null, "look": look })
	Events.rift_stirred.emit(plan["world"], gate, lead)


func _advance(rift: Dictionary, delta: float) -> void:
	if rift["phase"] == Phase.OMEN:
		if _battle.elapsed >= float(rift["at"]):
			_open(rift)
		return
	rift["left"] = float(rift["left"]) - delta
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


func _open(rift: Dictionary) -> void:
	var world: Dictionary = rift["world"]
	rift["phase"] = Phase.OPEN
	rift["left"] = float(_cfg.get("window_sec", 30.0))
	(rift["look"] as LOOK).open()
	_battle._fx.kick.add(0.4)
	_flash(rift, 0.8)
	var from := _battle.elapsed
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


## 틈이 열리고 닫히는 순간 그 시대의 빛이 전장을 스친다
func _flash(rift: Dictionary, power: float) -> void:
	_battle._fx.skill_fx.flash(_place(rift) + Vector3.UP * 2.0, Color(str(rift["world"]["color"])), power)


## 문지기가 틈에서 걸어 나와 그 앞을 지킨다. 상한이 차 있으면 다음 프레임에 다시 부른다
func _call_keeper(rift: Dictionary) -> void:
	var world: Dictionary = rift["world"]
	var m := _battle._spawner.call_one({ "monster": str(world["keeper"]), "hp": EndlessPlan.hp_mul(_battle.ring) * EndlessPlan.keeper_mul(_battle.ring) * float(world["keeper_hp"]),
			"ring": _battle.ring, "born": world, "main_road": true, "keeper": true }, _battle.elapsed, rift["gate"])
	if m == null:
		return
	m.steep(Color(str(world["color"])), STEEP.y)
	m.grow(float(world["keeper_size"]))
	var post := m.global_position + GUARD_AT
	post.y = _battle._layout.height_at(Vector2(post.x, post.z))
	m.stand_guard(post, float(rift["left"]))
	_battle._fx.kick.add(0.5)
	rift["keeper"] = m
	rift["seen"] = m.lives


## 그 고리에서 틈 하나를 닫으면 받는 골드
static func seal_gold(ring: int) -> int:
	return int(GameDB.bal("endless.rift.gold", 0)) + int(GameDB.bal("endless.rift.gold_ring", 0)) * ring


## 문지기의 남은 체력 비율 (아직 안 나왔으면 1)
static func keeper_ratio(rift: Dictionary) -> float:
	var keeper: Variant = rift["keeper"]
	if keeper == null or not is_instance_valid(keeper):
		return 1.0
	return clampf((keeper as Monster).hp / maxf(1.0, (keeper as Monster).max_hp), 0.0, 1.0)


## 틈이 닫힌다: 골드 · 보급 카드 · 충격파 · 수호석의 회복, 같은 변이가 새겨져 있었다면 하나 아문다
func _seal(rift: Dictionary) -> void:
	rift["phase"] = Phase.GONE
	sealed += 1
	var world: Dictionary = rift["world"]
	(rift["look"] as LOOK).collapse(true)
	## 보스 역할의 문지기(종탑)는 쓰러질 때 보스의 보급 카드를 이미 준다
	var paid := bool(GameDB.get_monster(GameDB.FROST.role_id(str(world["keeper"]))).get("is_boss", false))
	_battle.reward_rift(seal_gold(_battle.ring), 0 if paid else int(_cfg.get("cards", 0)))
	_battle._circle.heal(_battle._circle.max_hp * float(_cfg.get("heal", 0.0)))
	_flash(rift, 1.0)
	_battle._fx.kick.add(0.6)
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
		m.global_position += Vector3(0.45 if i % 2 == 0 else -0.45, 0.0, 0.2 * i)
