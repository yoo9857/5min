## 등급의 색 · 이름 · 차례 (용사 · 무기 · 타워 부품이 같이 쓴다)
class_name Rarity
extends RefCounted

const COLORS := { "common": Color(0.7, 0.7, 0.72), "rare": Color(0.35, 0.6, 1.0), "epic": Color(0.75, 0.45, 1.0), "legend": Color(1.0, 0.78, 0.25) }
## 높은 것부터 (정렬 순서)
const ORDER: Array[String] = ["legend", "epic", "rare", "common"]
const KEYS := { "common": "tower.rarity.common", "rare": "tower.rarity.rare", "epic": "tower.rarity.epic", "legend": "tower.rarity.legend" }


## 등급 이름 (지금 언어)
static func title(rarity: String) -> String:
	return T.t(str(KEYS.get(rarity, KEYS["common"])))
