## 「신의 축복」의 칸: 몸 오로라 · 타격 축복 · 날개처럼 용사가 두르는 빛. 창(AuraSheet)과 용사 · 무기 탭의 진입칸(aura_button)이 같은 목록을 쓴다.
## 칸 목록 = balance.json radiance.slots [{ id, kind, to }] (to = 빛줄기가 용사 몸에 닿는 자리, 0 ~ 1). 새 날개는 wings.csv 한 줄이면 고르는 자리에 나타난다.
## 새 종류(반지 · 발자국 …)는 slots 한 줄과 이 파일의 match 한 갈래씩이면 창과 진입칸에 함께 생긴다: 보이나 · 무엇이 끼워졌나 · 얼마나 찼나 · 올릴 수 있나 · 그림 · 이름
class_name Radiance
extends RefCounted

const AURA := "aura"
const WINGS := "wings"
const NAMES := { "character": "radiance.character", "strike": "radiance.strike", "wings": "radiance.wings" }
const Artwork := preload("res://game/app/pages/collection_art.gd")
const FEATHER := preload("res://art/ui/icons/wings.png")


## 지금 보이는 칸들. 가질 길이 없는 칸(한정 날개를 받지 않은 사람)은 빼서 빈칸을 자랑하지 않는다
static func slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: Dictionary in GameDB.bal("radiance.slots", []):
		if shown(slot):
			out.append(slot)
	return out


static func shown(slot: Dictionary) -> bool:
	match str(slot["kind"]):
		WINGS:
			return not HeroWings.owned().is_empty()
		_:
			return true


## pair = { character: 용사, weapon: 무기 } → 이 칸에 끼워진 것 ("" = 비어 있다)
static func item(slot: Dictionary, pair: Dictionary) -> String:
	match str(slot["kind"]):
		AURA:
			return Aura.SHARED if str(slot["id"]) == Aura.STRIKE else str(pair.get(str(slot["id"]), ""))
		WINGS:
			return str(slot["only"]) if slot.has("only") else HeroWings.worn()
	return ""


## 찬 단계 (0 = 빛나지 않는다) · 끝 단계 (1 이하면 단계 불씨를 그리지 않는다)
static func level(slot: Dictionary, pair: Dictionary) -> int:
	match str(slot["kind"]):
		AURA:
			return Aura.step(str(slot["id"]), item(slot, pair))
		WINGS:
			return 1 if HeroWings.worn() != "" and HeroWings.worn() == item(slot, pair) else 0
	return 0


static func most(slot: Dictionary) -> int:
	return Aura.max_step() if str(slot["kind"]) == AURA else 1


## 지금 바로 올릴 수 있나 (빨간 점)
static func ready(slot: Dictionary, pair: Dictionary) -> bool:
	return str(slot["kind"]) == AURA and Aura.check(str(slot["id"]), item(slot, pair)) == Aura.OK


static func picture(slot: Dictionary, pair: Dictionary) -> Texture2D:
	var id := item(slot, pair)
	if str(slot["kind"]) == WINGS:
		return FEATHER
	if id == "":
		return null
	return emblem(str(slot["id"]), id)


## 오로라 묶음의 그림: 용사의 얼굴 · 타격 축복의 황금 십자
static func emblem(pool: String, id: String) -> Texture2D:
	return SkillArt.icon("holy_light") if pool == Aura.STRIKE else Artwork.avatar(id)


## 칸 이름의 글자 키
static func title_key(slot: Dictionary) -> String:
	return str(NAMES.get(str(slot["id"]), "radiance.title"))


## 모든 빛이 함께 올리는 몫 (%, 저마다 곱해진다)
static func bonus(pair: Dictionary) -> float:
	var all := 1.0
	for pool: String in Aura.POOLS:
		all *= 1.0 + Aura.percent(Aura.step(pool, Aura.SHARED if pool == Aura.STRIKE else str(pair.get(pool, "")))) / 100.0
	return (all - 1.0) * 100.0
