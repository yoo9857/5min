## 광고 보상 배수 규칙 (docs/ADS.md · balance ad_reward). 서버 server/src/ad_reward.ts 와 같은 규칙 — 둘을 함께 고친다.
## 판이 끝나 결과를 기록할 때 제안 { id, base, mult } 을 만들고, 광고를 끝까지 보면 그 판에 한 번 base × (mult - 1) 을 더 준다.
extends RefCounted

## 받기 요청의 거절 까닭 (서버와 같은 이름): 이미 받았거나 없는 제안 · 오늘 다 받음
const ERR_CLAIMED := "claimed"
const ERR_LIMIT := "limit"


## 이번 판에 실제로 받은 코인 = 번 골드 + 첫 클리어 보상
static func base_of(gold_earned: int, first_reward: int) -> int:
	return maxi(0, gold_earned) + maxi(0, first_reward)


## 제안 배수: 0 = 제안 없음. used · jackpots = 오늘 이미 받은 광고 보상 수 · 그중 잭팟 수, roll = [0, 1) 난수
static func offer_mult(base: int, used: int, jackpots: int, roll: float) -> int:
	if not bool(GameDB.bal("ad_reward.enabled", false)) or base <= 0 or base < int(GameDB.bal("ad_reward.min_base", 1)):
		return 0
	if used >= int(GameDB.bal("ad_reward.daily_limit", 0)):
		return 0
	if jackpots < int(GameDB.bal("ad_reward.jackpot_daily_limit", 0)) and roll < float(GameDB.bal("ad_reward.jackpot_chance", 0.0)):
		return int(GameDB.bal("ad_reward.jackpot_mult", 3))
	return int(GameDB.bal("ad_reward.mult", 2))


## 더 주는 양 (base 는 이미 받았다)
static func bonus(base: int, mult: int) -> int:
	return maxi(0, base) * maxi(0, mult - 1)


static func is_jackpot(mult: int) -> bool:
	return mult > int(GameDB.bal("ad_reward.mult", 2))


## 서버 · 기기가 준 제안을 정리한다. 모양이 틀리면 {} (= 제안 없음)
static func clean_offer(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var offer: Dictionary = raw
	var id := str(offer.get("id", ""))
	var base := int(offer.get("base", 0))
	var mult := int(offer.get("mult", 0))
	if id == "" or base <= 0 or mult < 2:
		return {}
	return { "id": id, "base": base, "mult": mult }
