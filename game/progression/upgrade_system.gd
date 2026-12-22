## 보급 카드: 무작위 N장 제시 → 선택 → 타워 보정으로 쌓는다.
## kind = tower(타워 강화: 공격력·속도·사거리·둔화·폭발 범위·레이저 가속·회복량) / rune(새 능력: 연쇄·폭발·치명·얼음 가시).
## target = 타워 id 또는 all. 보정은 이미 지은 타워와 앞으로 지을 타워 모두에 적용된다 (tower_stats 로 계산).
class_name UpgradeSystem
extends RefCounted

const ALL := "all"
const RUNE := "rune"
## 계산 결과가 넘지 않는 범위 (카드를 아무리 쌓아도 게임이 깨지지 않게)
const MIN_INTERVAL := 0.08
const RANGE_LIMIT := Vector2(0.5, 12.0)
const MAX_SLOW := 0.9
const MAX_EXTRA_TARGETS := 6
const MAX_SPLASH := 4.0
const MAX_CRIT := 1.0
const MAX_RAMP := 2.0

var _cards: Array = []
var _stacks: Dictionary = {}
var _mods: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init(cards: Array, seed_value: int = -1) -> void:
	_cards = cards
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


func stack_of(id: String) -> int:
	return _stacks.get(id, 0)


## 지금까지 고른 카드 (처음 고른 순서 그대로): [{ card, stack }]
func taken() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in _stacks:
		for c: Dictionary in _cards:
			if str(c.get("id", "")) == id:
				out.append({ "card": c, "stack": int(_stacks[id]) })
	return out


## 아직 최대치가 아닌 카드 중 중복 없이 count 장. 남은 카드가 적으면 그만큼만.
func roll(count: int) -> Array:
	var pool := _cards.filter(func(c: Dictionary) -> bool: return stack_of(c["id"]) < int(c["max_stack"]))
	var picked := []
	while picked.size() < count and not pool.is_empty():
		picked.append(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))
	return picked


func apply(card: Dictionary) -> bool:
	var id := str(card.get("id", ""))
	if stack_of(id) >= int(card.get("max_stack", 0)):
		GameLog.warn("Upgrade", "'%s' 이미 최대치" % id)
		return false
	if not (str(card.get("op", "")) in ["add", "mul"]):
		GameLog.error("Upgrade", "'%s' 알 수 없는 연산 '%s'" % [id, card.get("op", "")])
		return false
	_mods.append({ "target": str(card.get("target", ALL)), "stat": str(card.get("stat", "")), "op": str(card["op"]),
		"value": float(card.get("value", 0.0)), "rune": str(card.get("kind", "")) == RUNE })
	_stacks[id] = stack_of(id) + 1
	return true


## 이 타워 종류의 지금 능력치 (기본값 + 지금까지 고른 카드). rules: balance 의 towers (splash_ratio, crit_mult)
func tower_stats(tower_id: String, base: Dictionary, rules: Dictionary) -> Dictionary:
	return compute(base, _mods.filter(func(m: Dictionary) -> bool: return m["target"] == ALL or m["target"] == tower_id), rules)


static func compute(base: Dictionary, mods: Array, rules: Dictionary) -> Dictionary:
	var s := {
		"damage": float(base.get("damage", 0.0)), "interval": float(base.get("interval", 1.0)), "range": float(base.get("range", 4.0)),
		"slow_ratio": float(base.get("slow_ratio", 0.0)), "slow_sec": float(base.get("slow_sec", 0.0)),
		"extra_targets": float(base.get("extra_targets", 0.0)), "splash": float(base.get("splash", 0.0)),
		"crit_chance": float(base.get("crit_chance", 0.0)), "runes": 0,
		"ramp": float(base.get("ramp", 0.0)), "heal": float(base.get("heal", 0.0)),
	}
	for m: Dictionary in mods:
		var stat: String = m["stat"]
		if not s.has(stat) or stat == "runes":
			continue
		s[stat] = float(s[stat]) + float(m["value"]) if m["op"] == "add" else float(s[stat]) * float(m["value"])
		if m["rune"]:
			s["runes"] = int(s["runes"]) + 1
	s["damage"] = maxf(0.0, s["damage"])
	s["interval"] = maxf(MIN_INTERVAL, s["interval"])
	s["range"] = clampf(s["range"], RANGE_LIMIT.x, RANGE_LIMIT.y)
	s["slow_ratio"] = clampf(s["slow_ratio"], 0.0, MAX_SLOW)
	s["slow_sec"] = maxf(0.0, s["slow_sec"])
	s["extra_targets"] = clampi(int(s["extra_targets"]), 0, MAX_EXTRA_TARGETS)
	s["splash"] = clampf(s["splash"], 0.0, MAX_SPLASH)
	s["crit_chance"] = clampf(s["crit_chance"], 0.0, MAX_CRIT)
	s["ramp"] = clampf(s["ramp"], 0.0, MAX_RAMP)
	s["heal"] = maxf(0.0, s["heal"])
	s["attack"] = str(base.get("attack", "single"))
	s["splash_ratio"] = clampf(float(rules.get("splash_ratio", 0.5)), 0.0, 1.0)
	s["crit_mult"] = maxf(1.0, float(rules.get("crit_mult", 2.0)))
	s["beam_max_mult"] = maxf(1.0, float(rules.get("beam_max_mult", 3.0)))
	s["beam_hold_gap"] = maxf(0.0, float(rules.get("beam_hold_gap", 0.0)))
	return s


## 카드 이름 · 설명 (글자 표 upgrade.<id>.name · desc, 없으면 upgrades.csv 의 글자)
static func card_name(card: Dictionary) -> String:
	return T.data("upgrade", str(card.get("id", "")), "name", str(card.get("name", "")))


static func card_desc(card: Dictionary) -> String:
	return T.data("upgrade", str(card.get("id", "")), "desc", str(card.get("desc", "")))

