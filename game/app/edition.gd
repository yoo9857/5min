## 판(에디션): 내보내기 기능 태그로 정한다. steam = 스팀(PC)판 — 현금 상점 · 광고 보상 · 2배속이 없고, 용사는 게임에서 번 재화로만 얻는다.
## demo = 스팀 무료 체험판 (steam 과 함께 붙인다) — 첫 챕터만 열린다. 폰 · 개발 실행에는 둘 다 없다. 정한 이유와 준비물은 docs/STEAM.md
class_name Edition
extends RefCounted

const DEMO_CHAPTER := "forest"
const SHOP: Array[String] = ["gacha", "currency"]
## 테스트에서 바꿔 본다
static var steam := OS.has_feature("steam")
static var demo := OS.has_feature("demo")


## 이 챕터를 할 수 있는 판인가
static func has_chapter(chapter_id: String) -> bool:
	return not demo or chapter_id == DEMO_CHAPTER


## 이 스테이지를 할 수 있는 판인가
static func has_stage(stage_id: String) -> bool:
	return has_chapter(str((GameDB.stages.get(stage_id, {}) as Dictionary).get("chapter", "")))


## 이 상점 칸이 있는 판인가
static func has_section(id: String) -> bool:
	return not steam or id in SHOP


## 상점 칸의 자리 (보이는 칸 중 몇 번째 × 칸 하나의 몫, 칸 하나의 몫)
static func section_span(id: String, all: Array[String]) -> Vector2:
	var shown := all.filter(has_section)
	var part := 1.0 / maxf(1.0, shown.size())
	return Vector2(maxi(0, shown.find(id)) * part, part)


## 팔 수 있는 상품인가 (스팀판은 게임에서 번 보석으로 바꾸는 것만)
static func sells(row: Dictionary) -> bool:
	return not steam or str(row.get("pay", "")) == "gems"


## 정식판 스팀 상점 주소 (balance steam.store_url, 스팀 앱 번호가 생기면 넣는다)
static func store_url() -> String:
	return str(GameDB.bal("steam.store_url", ""))
