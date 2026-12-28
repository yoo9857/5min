## 상점의 상품을 지금 살 수 없는 까닭 (단추에 그대로 적는다)
extends RefCounted

const StoreDoor := preload("res://game/net/store_door.gd")


## 살 수 있으면 "". 같은 혜택만 주는 상품은 다른 묶음으로 혜택을 모두 받았을 때도, 장터에 아직 없는 상품은 값을 알 때까지 잠근다
static func why(id: String) -> String:
	var row: Dictionary = GameDB.shop[id]
	if row["once"] and Profile.bought(id) > 0:
		return T.t("shop.bought")
	if row["pay"] == "krw" and StoreDoor.on() and StoreDoor.answered and not StoreDoor.prices.has(id):
		return T.t("story.preparing")
	return T.t("shop.owned") if _only_perks(row) and GameDB.shop_perks(row).all(Profile.has_perk) else ""


static func _only_perks(row: Dictionary) -> bool:
	return not GameDB.shop_perks(row).is_empty() and int(row["coins"]) + int(row["gems"]) + int(row.get("bonus", 0)) == 0 \
			and GameDB.shop_items(row).is_empty() and GameDB.shop_tickets(row).is_empty()
