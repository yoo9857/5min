## 긴 밤이 마물에게 입히는 것 (무한 모드, docs/DESIGN_ENDLESS.md): 방어력 · 밤의 적응 · 시공의 변이. 한 판의 모든 마물이 이 하나를 함께 본다.
##   방어력 armor: 받는 피해 × 100 / (100 + 방어력). 고리마다 오르고 몸(hides.csv)이 단단할수록 더 오른다
##   적응 hard: 가장 많이 맞은 때리는 방식(찌르기 · 베기 · 부수기 · 마법)에 익숙해진다. 다른 방식을 섞으면 도로 풀린다
##   변이 scars: 닫지 못한 틈이 남긴 버릇. tough 단단함 · mend 재생 · rush 돌진 · split 분열 · quick 빠름 (겹칠수록 세다)
## 노드를 찾지 않는 규칙이라 시험에서 그대로 검증한다. 시간은 NightWatch 가 넣어 준다.
class_name NightWard
extends RefCounted

const TRAITS: Array[String] = ["tough", "mend", "rush", "split", "quick"]
## 달아오른 걸음이 마물마다 어긋나는 정도
const STRIDE_GAP := 0.618

var clock := 0.0
var hard: Dictionary[String, int] = {}
var scars: Dictionary[String, int] = {}
## 쓰러진 자리에서 갈라질 몸들 (NightWatch 가 다음 프레임에 세운다 — 맞는 도중에 새 몸을 끼우지 않는다)
var shards: Array[Dictionary] = []
var _cfg: Dictionary = GameDB.bal("endless.traits", {})
var _adapt_step := float(GameDB.bal("endless.adapt.step", 0.0))
var _quick := 1.0
var _rush := 0.0
var _rush_every := 1.0
var _rush_sec := 0.0
var _mend := 0.0
var _mend_wait := 1.0


static func soak(value: float) -> float:
	return 100.0 / (100.0 + maxf(0.0, value))


## 그 고리에 태어난 몸의 방어력
static func armor_of(ring: int, hide: String) -> float:
	var weights: Dictionary = GameDB.bal("endless.armor_hide", {})
	return EndlessPlan.armor(ring) * float(weights.get(hide, 1.0))


## 이 방식의 피해가 지금의 밤에 얼마나 통하나 (1 = 그대로)
func yield_to(strike: String) -> float:
	return 1.0 - _adapt_step * float(hard.get(strike, 0))


func dress(m: Monster, ring: int) -> void:
	m.ward = self
	m.fury = EndlessPlan.damage_mul(ring)
	m.armor = armor_of(ring, str(m._def.get("hide", ""))) + trait_value("tough", "armor") * float(scars.get("tough", 0))


## 겹친 수까지 곱한 변이의 세기
func trait_value(id: String, key: String) -> float:
	return float((_cfg.get(id, {}) as Dictionary).get(key, 0.0))


func scar(id: String, stacks: int) -> void:
	scars[id] = maxi(0, stacks)
	if scars[id] == 0:
		scars.erase(id)
	_quick = 1.0 + trait_value("quick", "speed") * float(scars.get("quick", 0))
	_rush = trait_value("rush", "speed") * float(scars.get("rush", 0))
	_rush_every = maxf(1.0, trait_value("rush", "every"))
	_rush_sec = trait_value("rush", "sec")
	_mend = trait_value("mend", "share") * float(scars.get("mend", 0))
	_mend_wait = maxf(0.2, trait_value("mend", "wait"))


## 걸음 배수: 빠름은 늘, 돌진은 제 박자에 잠깐
func pace(m: Monster) -> float:
	return _quick + _rush if rushing(m) else _quick


func rushing(m: Monster) -> bool:
	return _rush > 0.0 and fmod(clock + float(m.get_instance_id() % 97) * STRIDE_GAP, _rush_every) < _rush_sec


## 한동안 맞지 않은 몸은 아문다 (보스는 아물지 않는다)
func tend(m: Monster, delta: float) -> void:
	if _mend > 0.0 and m.hp < m.max_hp and m.wound_age >= _mend_wait and not m.is_boss():
		m.hp = minf(m.max_hp, m.hp + m.max_hp * _mend * delta)


## 쓰러진 몸이 갈라지나: 작은 마물만, 갈라진 조각은 다시 갈라지지 않는다
func felled(m: Monster) -> void:
	var stacks := int(scars.get("split", 0))
	if stacks <= 0 or m.elite or m.is_boss() or m.bulk < 1.0:
		return
	if randf() < trait_value("split", "chance") * float(stacks):
		shards.append({ "id": m.monster_id, "path": m.way_left(), "hp": m.max_hp * trait_value("split", "hp"), "armor": m.armor, "aura": m.aura, "fury": m.fury })


## 많이 맞은 방식일수록 익숙해진다. 넘겨받은 피해 몫에서 으뜸이 share 를 넘으면 한 단계 오르고, 나머지는 한 단계 풀린다. 새로 익숙해진 방식("" = 없음)
func learn(tally: Dictionary) -> String:
	var total := 0.0
	var top := ""
	for strike: String in tally:
		total += float(tally[strike])
		if top == "" or float(tally[strike]) > float(tally[top]):
			top = strike
	if total <= 0.0 or float(tally[top]) / total < float(GameDB.bal("endless.adapt.share", 0.5)):
		top = ""
	var fresh := ""
	for strike: String in Affinity.STRIKES:
		var before := int(hard.get(strike, 0))
		var after := mini(int(GameDB.bal("endless.adapt.most", 5)), before + 1) if strike == top else maxi(0, before - 1)
		if strike == top and after > before:
			fresh = strike
		if after > 0:
			hard[strike] = after
		else:
			hard.erase(strike)
	return fresh
