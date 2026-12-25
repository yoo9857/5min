## 신의 축복에서 기르는 빛 (0 ~ balance aura.max 단계). 항상 성공. 몸 오로라(character)는 용사마다,
## 타격 축복(strike)은 계정에 하나: 어떤 용사가 어떤 무기를 들어도 함께 받는다 (전투의 무기 그림은 늘 그 용사의 기본 무기라, 무기마다 기르던 빛은 2026-12-25 에 없앴다).
## 값 = scales[지금 단계] 용의 비늘 + coins[지금 단계] 코인. 단계마다 공격력 · 체력이 조금 오르고 빛이 커진다 (그리기 = AuraLight · AuraLight2D · StrikeBless).
## 비늘은 잿불룡(보스 모드)을 이겨야 얻는다. 서버의 같은 규칙 = server/src/rules/aura.ts
class_name Aura
extends RefCounted

const OK := ""
const ERR_MAX := "max"
const ERR_COINS := "coins"
const ERR_SCALES := "scales"
const ERR_LOCKED := "locked"
const STRIKE := "strike"
## 타격 축복의 하나뿐인 자리 이름
const SHARED := "all"
const POOLS: Array[String] = ["character", STRIKE]
## 없앤 무기 오로라: 쓴 재료를 우편으로 돌려준다
const RETIRED := "weapon"


static func max_step() -> int:
	return int(GameDB.bal("aura.max", 3))


static func step(pool: String, id: String) -> int:
	return clampi(int(Profile._enhance_book("aura", pool).get(id, 0)), 0, max_step())


## 다음 단계로 올리는 용의 비늘 · 코인 (끝 단계면 0)
static func scales(pool: String, id: String) -> int:
	return _price("aura.scales", step(pool, id))


static func coins(pool: String, id: String) -> int:
	return _price("aura.coins", step(pool, id))


static func _price(key: String, at: int) -> int:
	var row: Array = GameDB.bal(key, [])
	return int(row[at]) if at < row.size() else 0


static func check(pool: String, id: String) -> String:
	if not (id == SHARED if pool == STRIKE else Profile.has(pool, id)):
		return ERR_LOCKED
	if step(pool, id) >= max_step():
		return ERR_MAX
	if Profile.currency("scales") < scales(pool, id):
		return ERR_SCALES
	if Profile.currency("coins") < coins(pool, id):
		return ERR_COINS
	return OK


## 한 단계 올린다 → OK 또는 이유 (실패하면 아무것도 바뀌지 않는다)
static func run(pool: String, id: String) -> String:
	var why := check(pool, id)
	if why != OK:
		return why
	var price := { "scales": scales(pool, id), "coins": coins(pool, id) }
	Profile._enhance_book("aura", pool)[id] = step(pool, id) + 1
	for key: String in price:
		Profile.spend(key, price[key])
	Profile.save_now()
	return OK


## 능력치: 단계마다 aura.stats 만큼 (곱). 몸 오로라와 타격 축복은 따로 곱해진다
static func mods(pool: String, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := step(pool, id)
	var table: Dictionary = GameDB.bal("aura.stats", {})
	for stat: String in table:
		if at > 0:
			out.append({ "stat": stat, "op": "mul", "value": 1.0 + float(table[stat]) * at })
	return out


## 지금 단계에서 오른 몫 (%, 공격력 기준 — 공격력과 체력이 같은 값이다)
static func percent(at: int) -> int:
	return roundi(float(GameDB.bal("aura.stats.damage", 0.0)) * at * 100.0)


static func strike() -> int:
	return step(STRIKE, SHARED)


## 예전 세이브의 무기 오로라에 쓴 비늘 · 코인을 우편으로 돌려주고 자리를 비운다 (한 번만). 서버의 같은 일 = migrations/022
static func retire_weapons() -> void:
	var old := Profile._enhance_book("aura", RETIRED)
	var back := { "scales": 0, "coins": 0 }
	for id: String in old:
		for at: int in clampi(int(old[id]), 0, max_step()):
			back["scales"] += _price("aura.scales", at)
			back["coins"] += _price("aura.coins", at)
	(Profile.data["enhance"]["aura"] as Dictionary).erase(RETIRED)
	if back["scales"] > 0:
		Profile.add_local_mail("aura", { "key": "mail.aura.title" }, { "key": "mail.aura.body" }, back)
