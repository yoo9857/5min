## 플레이어 프로필 (autoload Profile): 설정 · 누적 기록 · 마지막으로 고른 직업 · 재화(코인·보석). user://profile.json (SaveStore).
## 값이 바뀌면 바로 저장하고, 저장이 실패하면 dirty 로 남겨 앱이 백그라운드로 가거나 닫힐 때 한 번 더 시도한다.
## 세이브가 깨져 백업·기본값으로 시작했으면 recovered_notice 에 안내 문구를 남긴다 (로비가 한 번 보여 준다).
extends Node

const TAG := "Profile"
const PATH := "user://profile.json"
const VERSION := 1
## 닉네임 최대 글자 수
const NICKNAME_MAX := 8
const DEFAULTS := {
	"settings": { "volume": 0.8, "vibration": true, "language": "", "smooth_fps": true, "damage_numbers": true, "battle_speed_x2": true },
	"stats": { "plays": 0, "wins": 0, "best_sec": 0.0, "total_kills": 0, "total_gold": 0 },
	"selected_class": "",
	"wallet": { "coins": 0, "gems": 0 },
	"nickname": "",
	"shop": { "bought": {}, "perks": [] },
	"heroes": {},
	"hero_deck": [],
	"weapons": {},
	"story": { "stars": {}, "stage": "" },
	"paid": [],
	"presets": {},
	"gacha": { "owned": {}, "pity": {}, "free": {} },
	"enhance": { "levels": {}, "spent": {} },
}
## 재화: coins = 판에서 번 골드가 쌓인 것 (강화·상점용), gems = 유료 재화
const CURRENCIES: Array[String] = ["coins", "gems"]
## 진동 길이 (ms) — 용사가 맞았을 때
const HIT_VIBRATE_MS := 40
## 화면 주사율 제한: 부드럽게 / 배터리 아끼기
const FPS_SMOOTH := 60
const FPS_SAVER := 30
## 히어로 타워마다 저장해 두는 조립 세트 수
const PRESETS := 3

signal currency_changed(key: String, amount: int)

var data: Dictionary = {}
var store: SaveStore
var recovered_notice := ""
## 뽑지 않은 것도 모두 가진 것으로 본다 (저장하지 않는다 — 테스트 · 증거 도구가 켠다)
var unlock_all := false
var _dirty := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	open(PATH)


## 다른 파일로 열기 (테스트가 임시 경로를 쓴다)
func open(path: String) -> void:
	store = SaveStore.new(path, VERSION, DEFAULTS, {})
	data = store.load_data()
	recovered_notice = ""
	if store.last_error != "":
		GameLog.warn(TAG, "세이브 문제 → %s 에서 시작: %s" % [store.last_source, store.last_error])
		recovered_notice = "저장 데이터가 손상되어 백업에서 복구했어요." if store.last_source == SaveStore.SOURCE_BACKUP \
				else "저장 데이터를 읽지 못해 새로 시작했어요."
	_apply_settings()


func save_now() -> bool:
	_dirty = not store.save_data(data)
	return not _dirty


func setting(key: String) -> Variant:
	return (data["settings"] as Dictionary).get(key, (DEFAULTS["settings"] as Dictionary).get(key))


func set_setting(key: String, value: Variant) -> void:
	if not (DEFAULTS["settings"] as Dictionary).has(key):
		GameLog.error(TAG, "모르는 설정 '%s'" % key)
		return
	(data["settings"] as Dictionary)[key] = value
	_apply_settings()
	save_now()


func stat(key: String) -> float:
	return float((data["stats"] as Dictionary).get(key, 0))


## 이야기 진행: 스테이지를 깬 별 수 (0 = 아직)
func stage_stars(stage_id: String) -> int:
	return int((_story()["stars"] as Dictionary).get(stage_id, 0))


## 열린 스테이지인가: 이야기의 첫 스테이지거나 바로 앞 스테이지를 깼을 때
func stage_open(stage_id: String) -> bool:
	var ids := GameDB.stage_ids()
	var at := ids.find(stage_id)
	return at == 0 or (at > 0 and stage_stars(ids[at - 1]) > 0)


## 열린 챕터인가: 그 챕터의 첫 스테이지가 열렸을 때 (스테이지가 없는 챕터는 닫힘)
func chapter_open(chapter_id: String) -> bool:
	var ids := GameDB.stage_ids(chapter_id)
	return not ids.is_empty() and stage_open(ids[0])


## 출전할 스테이지: 고른 것이 열려 있으면 그것, 아니면 아직 못 깬 첫 스테이지 (다 깼으면 마지막)
func current_stage() -> String:
	var picked := str(_story().get("stage", ""))
	if GameDB.stages.has(picked) and stage_open(picked):
		return picked
	var ids := GameDB.stage_ids()
	for id: String in ids:
		if stage_stars(id) == 0:
			return id
	return ids.back() if not ids.is_empty() else ""


func select_stage(stage_id: String) -> bool:
	if not GameDB.stages.has(stage_id) or not stage_open(stage_id):
		return false
	_story()["stage"] = stage_id
	save_now()
	return true


## 스테이지 결과를 적는다. 이기면 별을 올리고(낮아지지는 않음), 처음 깬 것이면 보상 코인을 준다.
## 돌려줌 { stars, first_clear, reward, next } — next = 이번에 새로 열린 다음 스테이지 ("" = 없음)
func record_stage(stage_id: String, victory: bool, stars: int) -> Dictionary:
	var out := { "stars": 0, "first_clear": false, "reward": 0, "next": "" }
	if not victory or not GameDB.stages.has(stage_id):
		return out
	var before := stage_stars(stage_id)
	out["stars"] = clampi(stars, 1, 3)
	out["first_clear"] = before == 0
	(_story()["stars"] as Dictionary)[stage_id] = maxi(before, int(out["stars"]))
	if before == 0 and _mark_paid("stage:" + stage_id):
		out["reward"] = int((GameDB.stages[stage_id] as Dictionary).get("reward", 0))
		_add_currency("coins", int(out["reward"]))
	if before == 0:
		out["next"] = GameDB.next_stage(stage_id)
		if out["next"] != "":
			_story()["stage"] = out["next"]
	save_now()
	return out


## 모은 별 수 (chapter_id 를 주면 그 챕터만)
func total_stars(chapter_id: String = "") -> int:
	var n := 0
	for id: String in GameDB.stage_ids(chapter_id):
		n += stage_stars(id)
	return n


## 챕터 별 보상 상자: 받았나 / 받기 (별이 모자라거나 이미 받았으면 0, 받으면 코인 수)
func chest_claimed(chapter_id: String, index: int) -> bool:
	return index in ((_story().get("chests", {}) as Dictionary).get(chapter_id, []) as Array)


func claim_chest(chapter_id: String, index: int) -> int:
	var chests: Array = GameDB.bal("story.chests", [])
	if index < 0 or index >= chests.size() or chest_claimed(chapter_id, index):
		return 0
	var chest: Dictionary = chests[index]
	if total_stars(chapter_id) < int(chest.get("stars", 0)):
		return 0
	var story := _story()
	if not (story.get("chests") is Dictionary):
		story["chests"] = {}
	var got: Array = (story["chests"] as Dictionary).get(chapter_id, [])
	got.append(index)
	(story["chests"] as Dictionary)[chapter_id] = got
	var coins := int(chest.get("coins", 0)) if _mark_paid("chest:%s:%d" % [chapter_id, index]) else 0
	_add_currency("coins", coins)
	save_now()
	return coins


func _story() -> Dictionary:
	if not (data.get("story") is Dictionary):
		data["story"] = { "stars": {}, "stage": "" }
	var story: Dictionary = data["story"]
	if not (story.get("stars") is Dictionary):
		story["stars"] = {}
	return story


## 고른 직업 (없거나 사라졌거나 아직 얻지 못한 직업이면 처음 주는 용사 gacha.starter_class)
## 닉네임 (최대 NICKNAME_MAX 글자): 정하지 않았으면 기본 이름 (글자 표 profile.default_name)
func nickname() -> String:
	var name_text := str(data.get("nickname", "")).left(NICKNAME_MAX)
	return name_text if name_text != "" else T.t("profile.default_name")


func set_nickname(name_text: String) -> void:
	data["nickname"] = name_text.strip_edges().left(NICKNAME_MAX)
	save_now()


func selected_class() -> String:
	var id := str(data.get("selected_class", ""))
	if GameDB.classes.has(id) and has("character", id):
		return id
	var starter := str(GameDB.bal("gacha.starter_class", ""))
	if GameDB.classes.has(starter):
		return starter
	return str(GameDB.classes.keys()[0]) if not GameDB.classes.is_empty() else ""


func select_class(id: String) -> void:
	if not GameDB.classes.has(id) or not has("character", id):
		GameLog.warn(TAG, "없거나 아직 얻지 못한 직업 '%s' 선택 무시" % id)
		return
	data["selected_class"] = id
	save_now()


func record_battle(victory: bool, summary: Dictionary) -> void:
	var s: Dictionary = data["stats"]
	s["plays"] = int(s["plays"]) + 1
	s["wins"] = int(s["wins"]) + (1 if victory else 0)
	s["best_sec"] = maxf(float(s["best_sec"]), float(summary.get("survived_sec", 0.0)))
	s["total_kills"] = int(s["total_kills"]) + int(summary.get("kills", 0))
	s["total_gold"] = int(s["total_gold"]) + int(summary.get("gold_earned", 0))
	_add_currency("coins", int(summary.get("gold_earned", 0)))
	save_now()


func currency(key: String) -> int:
	return int((data["wallet"] as Dictionary).get(key, 0))


## 재화 변화는 저장 직전에 한 곳에서. 음수 결과는 만들지 않는다.
func _add_currency(key: String, amount: int) -> void:
	if not (key in CURRENCIES):
		GameLog.error(TAG, "모르는 재화 '%s'" % key)
		return
	var w: Dictionary = data["wallet"]
	w[key] = maxi(0, int(w.get(key, 0)) + amount)
	currency_changed.emit(key, int(w[key]))


## 값을 치른다: 모자라면 아무것도 안 하고 false (0 이하는 그냥 true)
func spend(key: String, amount: int) -> bool:
	if amount <= 0:
		return true
	if not (key in CURRENCIES) or currency(key) < amount:
		return false
	_add_currency(key, -amount)
	save_now()
	return true


## 뽑기 기록 (game/progression/gacha.gd): owned = 묶음별 { 물건: 가진 수 }, pity = 최고 등급이 안 나온 횟수, free = 무료 뽑기를 쓴 날짜
func _gacha() -> Dictionary:
	if not (data.get("gacha") is Dictionary):
		data["gacha"] = {}
	var book: Dictionary = data["gacha"]
	for key: String in ["owned", "pity", "free", "tickets"]:
		if not (book.get(key) is Dictionary):
			book[key] = {}
	return book


## 쓸 수 있는가: 뽑아서 가졌거나, 처음부터 주어진 것 (첫 용사 · 직업별 기본 무기 · 히어로 타워의 처음 부품)
func has(pool: String, item: String) -> bool:
	if unlock_all or bool(GameDB.bal("gacha.own_everything", false)) or owned(pool, item) > 0:
		return true
	match pool:
		"character":
			return item == str(GameDB.bal("gacha.starter_class", ""))
		"weapon":
			return bool((GameDB.weapons.get(item, {}) as Dictionary).get("starter", false))
		"part":
			for hero: Dictionary in GameDB.hero_towers.values():
				if TowerCraft.SLOTS.any(func(slot: String) -> bool: return str(hero.get(slot, "")) == item):
					return true
	return false


## 강화 기록 (game/progression/enhance.gd): levels = 묶음별 { 물건: 단계 }, spent = 묶음별 { 물건: 강화에 쓴 중복 수 }
func _enhance_book(key: String, pool: String) -> Dictionary:
	if not (data.get("enhance") is Dictionary):
		data["enhance"] = {}
	var book: Dictionary = data["enhance"]
	if not (book.get(key) is Dictionary):
		book[key] = {}
	var all: Dictionary = book[key]
	if not (all.get(pool) is Dictionary):
		all[pool] = {}
	return all[pool]


func enhance_level(pool: String, item: String) -> int:
	return clampi(int(_enhance_book("levels", pool).get(item, 0)), 0, int(GameDB.bal("enhance.max", 10)))


func set_enhance_level(pool: String, item: String, value: int) -> void:
	_enhance_book("levels", pool)[item] = clampi(value, 0, int(GameDB.bal("enhance.max", 10)))
	save_now()


func spent_dupes(pool: String, item: String) -> int:
	return int(_enhance_book("spent", pool).get(item, 0))


func spend_dupes(pool: String, item: String, count: int) -> void:
	if count > 0:
		_enhance_book("spent", pool)[item] = spent_dupes(pool, item) + count


## 뽑기로 얻어 가진 수
func owned(pool: String, item: String) -> int:
	var shelf: Variant = (_gacha()["owned"] as Dictionary).get(pool, {})
	return int((shelf as Dictionary).get(item, 0)) if shelf is Dictionary else 0


## 하나 얻는다 → 얻은 뒤의 수 (저장은 record_gacha 가 한 번에)
func gain(pool: String, item: String) -> int:
	var all: Dictionary = _gacha()["owned"]
	if not (all.get(pool) is Dictionary):
		all[pool] = {}
	var shelf: Dictionary = all[pool]
	shelf[item] = int(shelf.get(item, 0)) + 1
	return int(shelf[item])


func gacha_pity(pool: String) -> int:
	return int((_gacha()["pity"] as Dictionary).get(pool, 0))


func gacha_free_day(pool: String) -> String:
	return str((_gacha()["free"] as Dictionary).get(pool, ""))


## 뽑기 한 번(묶음)의 끝: 천장 횟수와, 무료였으면 그 날짜를 적고 저장
## 뽑기권 (상점 스페셜): 그 종류 뽑기에 재화 대신 쓴다
func tickets(pool: String) -> int:
	return int((_gacha()["tickets"] as Dictionary).get(pool, 0))


func add_tickets(pool: String, count: int) -> void:
	(_gacha()["tickets"] as Dictionary)[pool] = maxi(0, tickets(pool) + count)


func record_gacha(pool: String, pity: int, free_day: String) -> void:
	var book := _gacha()
	(book["pity"] as Dictionary)[pool] = pity
	if free_day != "":
		(book["free"] as Dictionary)[pool] = free_day
	save_now()


## 히어로 타워의 장착 부품 { base, body, weapon, rune }. 저장된 게 없거나 사라진 부품이면 그 타워의 처음 부품.
func hero_parts(hero_id: String) -> Dictionary:
	var hero: Dictionary = GameDB.hero_towers.get(hero_id, {})
	var saved: Dictionary = (data["heroes"] as Dictionary).get(hero_id, {})
	var out := {}
	for slot: String in TowerCraft.SLOTS:
		var pid := str(saved.get(slot, ""))
		var part: Dictionary = GameDB.tower_parts.get(pid, {})
		out[slot] = pid if str(part.get("slot", "")) == slot and has("part", pid) else str(hero.get(slot, ""))
	return out


## 조립 세트: 히어로 타워마다 조립을 PRESETS 벌 저장해 두고 바꿔 쓴다. 늘 "지금 고른 세트"를 고치는 것 — 부품을 끼우면 그 세트에 들어간다
func preset_index(hero_id: String) -> int:
	return clampi(int((_presets(hero_id)).get("active", 0)), 0, PRESETS - 1)


## 다른 세트로 바꾼다: 지금 조립을 지금 세트에 적어 두고, 고른 세트의 조립을 끼운다 (비어 있던 세트는 지금 조립으로 시작). 바뀌었으면 true
func select_preset(hero_id: String, index: int) -> bool:
	if not GameDB.hero_towers.has(hero_id) or index < 0 or index >= PRESETS or index == preset_index(hero_id):
		return false
	var book := _presets(hero_id)
	var sets: Array = book["sets"]
	sets[preset_index(hero_id)] = hero_parts(hero_id)
	var saved: Variant = sets[index]
	if saved is Dictionary and not (saved as Dictionary).is_empty():
		(data["heroes"] as Dictionary)[hero_id] = (saved as Dictionary).duplicate()
	book["active"] = index
	sets[index] = hero_parts(hero_id)
	save_now()
	return true


func _presets(hero_id: String) -> Dictionary:
	if not (data.get("presets") is Dictionary):
		data["presets"] = {}
	var all: Dictionary = data["presets"]
	if not (all.get(hero_id) is Dictionary):
		all[hero_id] = { "active": 0, "sets": [] }
	var book: Dictionary = all[hero_id]
	if not (book.get("sets") is Array):
		book["sets"] = []
	while (book["sets"] as Array).size() < PRESETS:
		(book["sets"] as Array).append({})
	return book


## 부위가 맞는 부품만 끼운다. 바뀌었으면 저장하고 true.
func equip_part(hero_id: String, slot: String, part_id: String) -> bool:
	var part: Dictionary = GameDB.tower_parts.get(part_id, {})
	if not GameDB.hero_towers.has(hero_id) or str(part.get("slot", "")) != slot or not has("part", part_id):
		GameLog.warn(TAG, "장착 거부: %s 의 %s 칸에 '%s'" % [hero_id, slot, part_id])
		return false
	var parts := hero_parts(hero_id)
	if parts[slot] == part_id:
		return false
	parts[slot] = part_id
	(data["heroes"] as Dictionary)[hero_id] = parts
	save_now()
	return true


## 출전 덱의 히어로 타워 (없는 것은 빼고 deck.hero_slots 개까지). 비어 있으면 가진 히어로 타워를 앞에서부터.
func hero_deck() -> Array[String]:
	var slots := int(GameDB.bal("deck.hero_slots", 3))
	var out: Array[String] = []
	for id: Variant in data.get("hero_deck", []):
		if GameDB.hero_towers.has(str(id)) and out.size() < slots and not (str(id) in out):
			out.append(str(id))
	if out.is_empty():
		for id: String in GameDB.hero_towers:
			if out.size() < slots:
				out.append(id)
	return out


## 용사(직업)가 장착한 무기 id ("" = 기본 무기). 사라졌거나 아직 얻지 못한 무기면 "". 무기는 어느 용사에게나 끼울 수 있다 (능력치만 준다)
func weapon_of(class_id: String) -> String:
	var id := str((data["weapons"] as Dictionary).get(class_id, ""))
	var w: Dictionary = GameDB.weapons.get(id, {})
	return id if not w.is_empty() and has("weapon", id) else ""


## 용사의 능력치에 쓰는 무기 id: 장착한 무기, 없으면 그 직업의 기본 무기 (그림은 늘 기본 무기 — HeroLook.worn)
func worn_weapon(class_id: String) -> String:
	var id := weapon_of(class_id)
	return id if id != "" else GameDB.starter_weapon(class_id)


## 무기 장착 (어느 무기든 어느 용사에게나). weapon_id "" 또는 그 용사의 기본 무기 = 해제. 바뀌었으면 저장하고 true.
func equip_weapon(class_id: String, weapon_id: String) -> bool:
	if not GameDB.classes.has(class_id) or (weapon_id != "" and (not GameDB.weapons.has(weapon_id) or not has("weapon", weapon_id))):
		GameLog.warn(TAG, "무기 장착 거부: %s 에게 '%s'" % [class_id, weapon_id])
		return false
	if weapon_id == GameDB.starter_weapon(class_id):
		weapon_id = ""
	if weapon_of(class_id) == weapon_id:
		return false
	(data["weapons"] as Dictionary)[class_id] = weapon_id
	save_now()
	return true


func vibrate_hit() -> void:
	if bool(setting("vibration")):
		Input.vibrate_handheld(HIT_VIBRATE_MS)


## 지금 쓰는 언어: 고른 언어, 안 골랐으면 기기 언어, 그것도 지원하지 않으면 영어(없으면 기본 언어)
func language() -> String:
	var codes := GameDB.locales()
	var picked := str(setting("language"))
	if picked in codes:
		return picked
	var device := OS.get_locale_language()
	if device in codes:
		return device
	return "en" if "en" in codes else codes[0]


## 이야기 진행(별 · 받은 상자 · 고른 스테이지)을 처음으로. 재화 · 장비 · 누적 기록은 그대로.
## 이미 받은 보상 기록(paid)은 지우지 않는다 → 초기화하고 다시 깨도 첫 클리어 보상 · 상자 코인을 또 받지 못한다
func reset_story() -> void:
	data["story"] = { "stars": {}, "stage": "" }
	save_now()


## 한 번만 주는 보상의 지급 기록. 처음이면 적고 true, 이미 받았으면 false
func _mark_paid(what: String) -> bool:
	if not (data.get("paid") is Array):
		data["paid"] = []
	var paid: Array = data["paid"]
	if what in paid:
		return false
	paid.append(what)
	return true


func _apply_settings() -> void:
	TranslationServer.set_locale(language())
	Engine.max_fps = FPS_SMOOTH if bool(setting("smooth_fps")) else FPS_SAVER
	var bus := AudioServer.get_bus_index("Master")
	var vol := clampf(float(setting("volume")), 0.0, 1.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(vol) if vol > 0.0 else -80.0)
	AudioServer.set_bus_mute(bus, vol <= 0.0)


func _notification(what: int) -> void:
	if _dirty and (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST):
		save_now()


## 상점: 이 상품을 몇 번 샀나
func bought(item_id: String) -> int:
	return int((_shop()["bought"] as Dictionary).get(item_id, 0))


## 평생 혜택 (no_ads · speed_x2)
func has_perk(perk: String) -> bool:
	return (_shop()["perks"] as Array).has(perk)


## 상점 상품 지급. 원(krw) 상품은 결제가 끝난 뒤 부른다 (지금은 테스트 결제가 바로 부름) · 보석(gems) 상품은 여기서 보석을 뺀다.
## 한 번만인 상품을 또 사거나 보석이 모자라면 false (아무것도 바뀌지 않음)
func grant_purchase(item_id: String) -> bool:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	if row.is_empty() or (bool(row.get("once", false)) and bought(item_id) > 0):
		return false
	if str(row.get("pay", "krw")) == "gems" and not spend("gems", int(row.get("price", 0))):
		return false
	var shop := _shop()
	(shop["bought"] as Dictionary)[item_id] = bought(item_id) + 1
	for perk: String in GameDB.shop_perks(row):
		if not (shop["perks"] as Array).has(perk):
			(shop["perks"] as Array).append(perk)
	_add_currency("coins", int(row.get("coins", 0)))
	_add_currency("gems", int(row.get("gems", 0)) + int(row.get("bonus", 0)))
	for pair: Array in GameDB.shop_items(row):
		gain(str(pair[0]), str(pair[1]))
	var granted := GameDB.shop_tickets(row)
	for pool: String in granted:
		add_tickets(pool, int(granted[pool]))
	save_now()
	return true


func _shop() -> Dictionary:
	if not (data.get("shop") is Dictionary):
		data["shop"] = { "bought": {}, "perks": [] }
	var shop: Dictionary = data["shop"]
	if not (shop.get("bought") is Dictionary):
		shop["bought"] = {}
	if not (shop.get("perks") is Array):
		shop["perks"] = []
	return shop

