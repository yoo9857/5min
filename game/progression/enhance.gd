## 강화 (+0 ~ balance enhance.max): 무기 · 용사 모두. 항상 성공.
## 값 = coin_base[등급] × coin_growth^지금 단계 (코인). 정해진 단계(enhance.dupes)로 올라갈 때는 같은 물건 중복도 든다
## (중복 = 뽑기로 얻은 수 − 1 − 이미 쓴 수). +11 부터는 중복 대신 용의 발톱(enhance.claws)이 든다. 결과는 Profile 에 (enhance_level · spend_dupes).
class_name Enhance
extends RefCounted

const OK := ""
const ERR_MAX := "max"
const ERR_COINS := "coins"
const ERR_DUPES := "dupes"
const ERR_CLAWS := "claws"
const ERR_LOCKED := "locked"


static func max_level() -> int:
	return int(GameDB.bal("enhance.max", 10))


static func level(pool: String, id: String) -> int:
	return Profile.enhance_level(pool, id)


## 등급: 무기는 weapons.csv, 용사는 뽑기 표(gacha.csv) — 없으면 rare
static func rarity(pool: String, id: String) -> String:
	if pool == "weapon":
		return str((GameDB.weapons.get(id, {}) as Dictionary).get("rarity", "common"))
	for row: Dictionary in GameDB.gacha:
		if str(row["pool"]) == pool and str(row["item"]) == id:
			return str(row["rarity"])
	return "rare"


## 다음 단계로 올리는 코인
static func cost(pool: String, id: String) -> int:
	var base := float((GameDB.bal("enhance.coin_base", {}) as Dictionary).get(rarity(pool, id), 100))
	return roundi(base * pow(float(GameDB.bal("enhance.coin_growth", 1.3)), level(pool, id)))


## 이 단계로 올라올 때 든 재료 { claws, dupes } (강화 의식이 보여 준다)
static func spent_for(reached: int) -> Dictionary:
	return { "claws": int((GameDB.bal("enhance.claws", {}) as Dictionary).get(str(reached), 0)), "dupes": int((GameDB.bal("enhance.dupes", {}) as Dictionary).get(str(reached), 0)) }


## 다음 단계로 올리는 데 드는 중복 수
static func dupes_needed(pool: String, id: String) -> int:
	return int((GameDB.bal("enhance.dupes", {}) as Dictionary).get(str(level(pool, id) + 1), 0))


## 다음 단계로 올리는 데 드는 용의 발톱 (잿불룡을 이겨 얻는다)
static func claws_needed(pool: String, id: String) -> int:
	return int((GameDB.bal("enhance.claws", {}) as Dictionary).get(str(level(pool, id) + 1), 0))


## 발톱이 모자랄 때의 안내 (몇 개 더 · 어디서)
static func claws_text(pool: String, id: String) -> String:
	return T.t("enhance.short_claws", [maxi(1, claws_needed(pool, id) - Profile.currency("claws"))])


## 올리지 못했을 때의 안내 한 줄: 무엇이 얼마나 모자라나 (용사 · 무기 화면이 같이 쓴다)
static func short_text(pool: String, id: String, reason: String) -> String:
	if reason == ERR_CLAWS:
		return claws_text(pool, id)
	if reason == ERR_COINS:
		var coins := cost(pool, id) - Profile.currency("coins")
		return T.t("collection.more_coins", [coins]) if coins > 0 else T.t("enhance.short_coins")
	var copies := dupes_needed(pool, id) - dupes_have(pool, id)
	return T.t("weapon.more_copies" if pool == "weapon" else "collection.more_copies", [copies]) if copies > 0 else T.t("enhance.short_dupes")


static func dupes_have(pool: String, id: String) -> int:
	return maxi(0, Profile.owned(pool, id) - 1 - Profile.spent_dupes(pool, id))


## 지금 올릴 수 있나 (OK 또는 이유)
static func check(pool: String, id: String) -> String:
	if not Profile.has(pool, id):
		return ERR_LOCKED
	if level(pool, id) >= max_level():
		return ERR_MAX
	if Profile.currency("coins") < cost(pool, id):
		return ERR_COINS
	if dupes_have(pool, id) < dupes_needed(pool, id):
		return ERR_DUPES
	if Profile.currency("claws") < claws_needed(pool, id):
		return ERR_CLAWS
	return OK


## 한 단계 올린다 → OK 또는 이유 (실패하면 아무것도 바뀌지 않는다)
static func run(pool: String, id: String) -> String:
	var why := check(pool, id)
	if why != OK:
		return why
	var dupes := dupes_needed(pool, id)
	var claws := claws_needed(pool, id)
	if not Profile.spend("coins", cost(pool, id)):
		return ERR_COINS
	Profile.spend("claws", claws)
	Profile.spend_dupes(pool, id, dupes)
	Profile.set_enhance_level(pool, id, level(pool, id) + 1)
	return OK
