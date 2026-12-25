## 플레이어 프로필 (autoload Profile): 설정 · 누적 기록 · 마지막으로 고른 직업 · 재화(코인·보석). user://profile.json (SaveStore).
## 값이 바뀌면 바로 저장하고, 저장이 실패하면 dirty 로 남겨 앱이 백그라운드로 가거나 닫힐 때 한 번 더 시도한다.
## 세이브가 깨져 백업·기본값으로 시작했으면 recovered_notice 에 안내 문구를 남긴다 (로비가 한 번 보여 준다).
extends Node

const TAG := "Profile"
const RaidRules := preload("res://game/net/raid_rules.gd")
const PATH := "user://profile.json"
const VERSION := 1
## 닉네임 최대 글자 수
const NICKNAME_MAX := 8
const DEFAULTS := {
	"settings": { "volume": 0.8, "vibration": true, "language": "", "fps": "auto", "damage_numbers": true, "skill_timer": true, "calm_fx": false, "guided": false, "lessons": {}, "battle_speed_x2": true, "landscape": false, "screen_picked": false, "dev_mode": true, "terms_agreed": "", "review_asked": false, "news_seen": 0, "news_update": "", "news_shut": 0 },
	"stats": { "plays": 0, "wins": 0, "best_sec": 0.0, "total_kills": 0, "total_gold": 0 },
	"selected_class": "",
	"wallet": { "coins": 0, "gems": 0, "claws": 0, "scales": 0 },
	"nickname": "",
	"shop": { "bought": {}, "perks": [] },
	"attendance": { "count": 0, "last_day": "" },
	"daily": { "day": "", "progress": {}, "claimed": [], "chests": [] },
	"events": {},
	"mail": { "items": [], "next_id": 1, "welcomed": false },
	"mail_unclaimed": 0,
	"endless": { "best_sec": 0.0, "best_ring": 0, "plays": 0 },
	"raid": {},
	"heroes": {},
	"hero_deck": [], "wings": "auto",
	"weapons": {},
	"story": { "stars": {}, "stage": "" },
	"paid": [],
	"tower_discoveries": {},
	"gacha": { "owned": {}, "pity": {}, "free": {}, "tickets": {} },
	"enhance": { "levels": {}, "spent": {}, "aura": {} },
}
## 재화: coins = 판에서 번 골드가 쌓인 것 (강화·상점용), gems = 유료 재화, claws · scales = 잿불룡의 발톱(+11 강화) · 비늘(오로라)
const CURRENCIES: Array[String] = ["coins", "gems", "claws", "scales"]
## 진동 길이 (ms) — 용사가 맞았을 때
const HIT_VIBRATE_MS := 40
const TowerRecord := preload("res://game/app/tower_record.gd")

signal currency_changed(key: String, amount: int)
## 서버가 보낸 상태로 지갑 · 보유 · 진행이 바뀌었다 (Backend http 모드) — 화면이 다시 그린다
signal server_state_applied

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
	FrameRate.carry_old(data["settings"])
	if data.has("presets"):
		TowerRecord.split_sets(data, data["presets"])
		data.erase("presets")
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


## 개발자 모드: tools/dev_run.py 로 켠 개발 실행(DevReload)에서 설정 dev_mode 가 켜져 있으면 — 챕터 · 스테이지가 모두 열린다.
## 출시 빌드 · 테스트 · 증거 도구(dev_run 을 거치지 않음)에서는 늘 꺼져 있다
func dev_mode() -> bool:
	return DevReload.enabled and bool(setting("dev_mode"))


## 이야기 진행: 스테이지를 깬 별 수 (0 = 아직)
func stage_stars(stage_id: String) -> int:
	return int((_story()["stars"] as Dictionary).get(stage_id, 0))


## 열린 스테이지인가: 이야기의 첫 스테이지거나 바로 앞 스테이지를 깼을 때
func stage_open(stage_id: String) -> bool:
	if dev_mode() or not Edition.has_stage(stage_id):
		return Edition.has_stage(stage_id) and GameDB.stages.has(stage_id)
	var ids := GameDB.stage_ids()
	var at := ids.find(stage_id)
	return at == 0 or (at > 0 and stage_stars(ids[at - 1]) > 0)


## 열린 챕터인가: 그 챕터의 첫 스테이지가 열렸을 때 (스테이지가 없는 챕터는 닫힘). 개발자 모드는 모든 챕터
func chapter_open(chapter_id: String) -> bool:
	if dev_mode():
		return GameDB.chapters.has(chapter_id)
	var ids := GameDB.stage_ids(chapter_id)
	return not ids.is_empty() and stage_open(ids[0])


## 출전할 스테이지: 고른 것이 열려 있으면 그것, 아니면 아직 못 깬 첫 스테이지 (다 깼으면 마지막)
func current_stage() -> String:
	var picked := str(_story().get("stage", ""))
	if GameDB.stages.has(picked) and stage_open(picked):
		return picked
	var ids := GameDB.stage_ids().filter(Edition.has_stage)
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


## 스테이지 결과가 무엇이 될지 (바꾸지 않는다): { stars, first_clear, reward, next }. 전투 결과 화면은 이것을 보여 주고,
## 실제 기록은 Backend.report_battle 이 한다 (local = record_stage, http = 서버) — 둘이 같은 값을 내도록 record_stage 도 이것을 쓴다
func stage_outcome(stage_id: String, victory: bool, stars: int) -> Dictionary:
	var out := { "stars": 0, "first_clear": false, "reward": 0, "next": "" }
	if not victory or not GameDB.stages.has(stage_id):
		return out
	var before := stage_stars(stage_id)
	out["stars"] = clampi(stars, 1, 3)
	out["first_clear"] = before == 0
	if before == 0:
		var paid: Array = data.get("paid", []) if data.get("paid") is Array else []
		out["reward"] = 0 if ("stage:" + stage_id) in paid else int((GameDB.stages[stage_id] as Dictionary).get("reward", 0))
		out["next"] = GameDB.next_stage(stage_id)
	return out


## 스테이지 결과를 적는다. 이기면 별을 올리고(낮아지지는 않음), 처음 깬 것이면 보상 코인을 준다.
## 돌려줌 { stars, first_clear, reward, next } — next = 이번에 새로 열린 다음 스테이지 ("" = 없음)
func record_stage(stage_id: String, victory: bool, stars: int) -> Dictionary:
	var out := stage_outcome(stage_id, victory, stars)
	if int(out["stars"]) == 0:
		return out
	(_story()["stars"] as Dictionary)[stage_id] = maxi(stage_stars(stage_id), int(out["stars"]))
	if int(out["reward"]) > 0 and _mark_paid("stage:" + stage_id):
		_add_currency("coins", int(out["reward"]))
	go_next(str(out["next"]))
	save_now()
	return out


## 새로 열린 다음 스테이지를 출전 스테이지로 (서버 결과에도 쓴다)
func go_next(next_id: String) -> void:
	if next_id != "" and GameDB.stages.has(next_id):
		_story()["stage"] = next_id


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


func set_nickname(name_text: String) -> bool:
	var previous := str(data.get("nickname", ""))
	data["nickname"] = name_text.strip_edges().left(NICKNAME_MAX)
	if save_now():
		return true
	data["nickname"] = previous
	return false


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
	if str(summary.get("mode", "")) != EndlessPlan.MODE:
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


func _gacha_field(key: String) -> Dictionary:
	var book: Variant = data.get("gacha")
	return book[key] if book is Dictionary and book.get(key) is Dictionary else {}


func _gacha_for_write() -> Dictionary:
	if not (data.get("gacha") is Dictionary):
		data["gacha"] = {}
	for key: String in DEFAULTS["gacha"]:
		data["gacha"][key] = _gacha_field(key)
	return data["gacha"]


## 쓸 수 있는가: 뽑아서 가졌거나, 처음부터 주어진 것 (첫 용사 · 직업별 기본 무기 · 히어로 타워의 처음 부품)
func has(pool: String, item: String) -> bool:
	if unlock_all or (bool(GameDB.bal("gacha.own_everything", false)) and not Edition.steam) or owned(pool, item) > 0:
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


## 강화 기록 (game/progression/enhance.gd): levels = 묶음별 { 물건: 단계 }, spent = 묶음별 { 물건: 강화에 쓴 중복 수 }, aura = 묶음별 { 물건: 오로라 단계 } (aura.gd)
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
	var shelf: Variant = _gacha_field("owned").get(pool, {})
	return int((shelf as Dictionary).get(item, 0)) if shelf is Dictionary else 0


## 하나 얻는다 → 얻은 뒤의 수 (저장은 record_gacha 가 한 번에)
func gain(pool: String, item: String) -> int:
	var all: Dictionary = _gacha_for_write()["owned"]
	if not (all.get(pool) is Dictionary):
		all[pool] = {}
	var shelf: Dictionary = all[pool]
	shelf[item] = int(shelf.get(item, 0)) + 1
	return int(shelf[item])


func gacha_pity(pool: String) -> int:
	return int(_gacha_field("pity").get(pool, 0))


func gacha_free_day(pool: String) -> String:
	return str(_gacha_field("free").get(pool, ""))


func tickets(pool: String) -> int:
	return int(_gacha_field("tickets").get(pool, 0))


func add_tickets(pool: String, count: int) -> void:
	(_gacha_for_write()["tickets"] as Dictionary)[pool] = maxi(0, tickets(pool) + count)


func record_gacha(pool: String, pity: int, free_day: String) -> void:
	var book := _gacha_for_write()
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


## 특별 타워를 처음 고르면 지금 보던 조립으로 시작한다 (그때부터 전투의 특별 타워 칸에 나온다). 새로 만들었으면 true
func start_tower(hero_id: String, like: String) -> bool:
	if not GameDB.hero_towers.has(hero_id) or is_assembled(hero_id):
		return false
	data["heroes"][hero_id] = hero_parts(like)
	save_now()
	return true


## 전투에 나오는 특별 타워인가: 첫 번째는 언제나, 나머지는 조립한 뒤부터
func is_assembled(hero_id: String) -> bool:
	return (data["heroes"] as Dictionary).has(hero_id) or hero_id == GameDB.hero_towers.keys()[0]


func equip_part(hero_id: String, slot: String, part_id: String) -> bool:
	if not TowerCraft.SLOTS.has(slot):
		return false
	var parts := hero_parts(hero_id)
	parts[slot] = part_id
	return equip_tower(hero_id,parts)


func equip_tower(hero_id: String, parts: Dictionary) -> bool:
	if parts == hero_parts(hero_id) or not TowerRecord.equip(data,hero_id,parts,has):
		return false
	save_now()
	return true


func equip_recipe(hero_id: String, recipe_id: String) -> bool:
	var parts := TowerRecord.recall(data,hero_parts(hero_id),recipe_id)
	return not parts.is_empty() and equip_tower(hero_id,parts)


func recipe_known(id: String) -> bool:
	return TowerRecord.recipe_known(data,id)


func import_tower_discoveries(hero_id: String) -> void:
	if TowerRecord.import_saved(data,hero_parts(hero_id)):
		save_now()


## 전투에 데려가는 특별 타워 = 조립한 것들을 번호 순서로 deck.hero_slots 개까지. hero_deck 에 적힌 것이 있으면 그것이 먼저다 (증거 도구 · 시험)
func hero_deck() -> Array[String]:
	var slots := int(GameDB.bal("deck.hero_slots", 3))
	var out: Array[String] = []
	for id: Variant in (data.get("hero_deck", []) as Array) + GameDB.hero_towers.keys().filter(is_assembled):
		if GameDB.hero_towers.has(str(id)) and out.size() < slots and not (str(id) in out):
			out.append(str(id))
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
## 이 기기의 세이브를 처음 상태로 (계정 삭제 뒤). 설정(소리 · 언어)은 남긴다
func wipe() -> void:
	var settings: Dictionary = (data.get("settings", {}) as Dictionary).duplicate(true)
	data = DEFAULTS.duplicate(true)
	data["settings"] = settings
	Gacha.server_day = ""
	save_now()
	for key: String in CURRENCIES:
		currency_changed.emit(key, 0)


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
	Engine.max_fps = FrameRate.cap(str(setting("fps")))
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


## 출석: 지금까지 받은 날 수 · 마지막으로 받은 날 (YYYY-MM-DD, Gacha.today 기준)
func attendance_count() -> int:
	return int(_attendance().get("count", 0))


func attendance_last_day() -> String:
	return str(_attendance().get("last_day", ""))


## 오늘 받을 수 있나
func attendance_ready() -> bool:
	return not GameDB.attendance.is_empty() and attendance_last_day() != Gacha.today()


## 다음에 받을 칸 (0 부터, 표를 다 돌면 다시 0)
func attendance_next() -> int:
	return attendance_count() % maxi(1, GameDB.attendance.size())


## 오늘 출석 보상을 받는다 → 받은 표의 줄 ({} = 이미 받음). 화면은 Backend.claim_attendance 로
func claim_attendance() -> Dictionary:
	if not attendance_ready():
		return {}
	var row: Dictionary = GameDB.attendance[attendance_next()]
	_grant_reward(row)
	var book := _attendance()
	book["count"] = attendance_count() + 1
	book["last_day"] = Gacha.today()
	save_now()
	return row


## 보상 한 묶음 지급: coins · gems · tickets(pool:장수) — 출석 · 일일 미션 · 점수 상자가 같이 쓴다
func _grant_reward(row: Dictionary) -> void:
	_add_currency("coins", int(row.get("coins", 0)))
	_add_currency("gems", int(row.get("gems", 0)))
	var granted := GameDB.shop_tickets(row)
	for pool: String in granted:
		add_tickets(pool, int(granted[pool]))


## 일일 미션: 오늘(Gacha.today) 의 진행 { event: 수 } · 받은 미션 · 받은 점수 상자. 날이 바뀌면 처음으로
func daily_progress(event: String) -> int:
	return int((_daily()["progress"] as Dictionary).get(event, 0))


## 진행을 센다: 일일 미션 + 지금 열린 미션 이벤트 (Backend 의 local 처리가 행동이 성공한 뒤에 부른다 — http 는 서버가 센다)
func daily_bump(event: String, amount: int) -> void:
	if amount <= 0:
		return
	var progress: Dictionary = _daily()["progress"]
	progress[event] = daily_progress(event) + amount
	for eid: String in events_open():
		if str((GameDB.events[eid] as Dictionary)["kind"]) == "missions":
			var book: Dictionary = _event(eid)["progress"]
			book[event] = event_progress(eid, event) + amount
	save_now()


func daily_done(mission_id: String) -> bool:
	var row: Dictionary = GameDB.missions.get(mission_id, {})
	return not row.is_empty() and daily_progress(str(row["event"])) >= int(row["goal"])


func daily_claimed(mission_id: String) -> bool:
	return (_daily()["claimed"] as Array).has(mission_id)


## 오늘 모은 미션 점수 (받은 미션의 points 합)
func daily_points() -> int:
	var total := 0
	for id: Variant in _daily()["claimed"]:
		total += int((GameDB.missions.get(str(id), {}) as Dictionary).get("points", 0))
	return total


func daily_chest_claimed(index: int) -> bool:
	return (_daily()["chests"] as Array).has(index)


## 점수 상자를 열 수 있나 (점수가 되고 아직 안 받음)
func daily_chest_ready(index: int) -> bool:
	var chests: Array = GameDB.bal("missions.chests", [])
	return index >= 0 and index < chests.size() and not daily_chest_claimed(index) and daily_points() >= int((chests[index] as Dictionary).get("points", 0))


## 받을 것이 있나 (끝낸 미션 · 열 수 있는 상자) — 배지의 빨간 점
func daily_claimable() -> bool:
	for id: String in GameDB.mission_ids():
		if daily_done(id) and not daily_claimed(id):
			return true
	for i: int in (GameDB.bal("missions.chests", []) as Array).size():
		if daily_chest_ready(i):
			return true
	return false


## 끝낸 미션의 보상을 받는다 → 받은 행 ({} = 아직 · 이미 받음). 화면은 Backend.claim_daily 로
func claim_daily(mission_id: String) -> Dictionary:
	if not daily_done(mission_id) or daily_claimed(mission_id):
		return {}
	var row: Dictionary = GameDB.missions[mission_id]
	_grant_reward(row)
	(_daily()["claimed"] as Array).append(mission_id)
	save_now()
	return row


## 점수 상자를 연다 → 받은 상자 ({} = 아직 · 이미 받음). 화면은 Backend.claim_daily_chest 로
func claim_daily_chest(index: int) -> Dictionary:
	if not daily_chest_ready(index):
		return {}
	var chest: Dictionary = (GameDB.bal("missions.chests", []) as Array)[index]
	_grant_reward(chest)
	(_daily()["chests"] as Array).append(index)
	save_now()
	return chest


## 이벤트: 오늘(Gacha.today) 기간 안인 것 · 곧 시작하는 것 (balance events.preview_days 안), order 순
func events_open() -> Array[String]:
	var today := Gacha.today()
	return GameDB.event_ids().filter(func(id: String) -> bool:
		var row: Dictionary = GameDB.events[id]
		return str(row["start"]) <= today and today <= str(row["end"]))


func events_soon() -> Array[String]:
	var today := Gacha.today()
	var limit := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(today + "T00:00:00") + int(GameDB.bal("events.preview_days", 21)) * 86400)
	return GameDB.event_ids().filter(func(id: String) -> bool:
		var start := str((GameDB.events[id] as Dictionary)["start"])
		return today < start and start <= limit)


func event_is_open(event_id: String) -> bool:
	return events_open().has(event_id)


## 미션 이벤트: 기간 동안 센 진행 · 받은 미션
func event_progress(event_id: String, action: String) -> int:
	return int((_event(event_id)["progress"] as Dictionary).get(action, 0))


func event_mission_done(event_id: String, mission_id: String) -> bool:
	var row := GameDB.event_mission(event_id, mission_id)
	return not row.is_empty() and event_progress(event_id, str(row["event"])) >= int(row["goal"])


func event_mission_claimed(event_id: String, mission_id: String) -> bool:
	return (_event(event_id)["claimed"] as Array).has(mission_id)


## 끝낸 이벤트 미션의 보상 → 받은 줄 ({} = 아직 · 이미 받음 · 기간 밖). 화면은 Backend.claim_event_mission 으로
func claim_event_mission(event_id: String, mission_id: String) -> Dictionary:
	if not event_is_open(event_id) or not event_mission_done(event_id, mission_id) or event_mission_claimed(event_id, mission_id):
		return {}
	var row := GameDB.event_mission(event_id, mission_id)
	_grant_reward(row)
	(_event(event_id)["claimed"] as Array).append(mission_id)
	save_now()
	return row


## 출석 이벤트: 받은 날 수 · 오늘 받을 수 있나 (기간 안 · 오늘 아직 · 끝까지 안 받음)
func event_login_count(event_id: String) -> int:
	return int((_event(event_id)["login"] as Dictionary).get("count", 0))


func event_login_ready(event_id: String) -> bool:
	var login: Dictionary = _event(event_id)["login"]
	return event_is_open(event_id) and str(login.get("last_day", "")) != Gacha.today() and event_login_count(event_id) < (GameDB.event_login.get(event_id, []) as Array).size()


## 오늘 출석 이벤트 보상 → 받은 줄 ({} = 받을 수 없음). 화면은 Backend.claim_event_login 으로
func claim_event_login(event_id: String) -> Dictionary:
	if not event_login_ready(event_id):
		return {}
	var row: Dictionary = (GameDB.event_login[event_id] as Array)[event_login_count(event_id)]
	_grant_reward(row)
	_event(event_id)["login"] = { "count": event_login_count(event_id) + 1, "last_day": Gacha.today() }
	save_now()
	return row


## 그 이벤트에서 받을 것이 있나 (칩 · 배지의 빨간 점)
func event_claimable(event_id: String) -> bool:
	if not event_is_open(event_id):
		return false
	if str((GameDB.events[event_id] as Dictionary)["kind"]) == "login":
		return event_login_ready(event_id)
	for row: Dictionary in GameDB.event_missions.get(event_id, []):
		if event_mission_done(event_id, str(row["id"])) and not event_mission_claimed(event_id, str(row["id"])):
			return true
	return false


func events_claimable() -> bool:
	return events_open().any(func(id: String) -> bool: return event_claimable(id))


## 현재 레이드 규칙 버전에서 승리한 최단 시간. 첫 승리 전은 0.
func raid_best_ms() -> int:
	return int(RaidRules.record(data.get("raid", {})).get("best_ms", 0))


func raid_reward() -> int:
	return RaidRules.reward(data.get("raid", {}), RaidRules.today(), GameDB.bal("boss", {}))


## 무한 모드 기록: 가장 오래 버틴 초 · 가장 높은 고리 · 판 수 (이야기의 "가장 오래 버틴 시간"과 따로)
func endless_best_sec() -> float:
	return float(_endless().get("best_sec", 0.0))


func endless_best_ring() -> int:
	return int(_endless().get("best_ring", 0))


## 무한 모드 한 판을 적는다 → { best_sec, best_ring, new_record }. 화면은 Backend.report_battle 로
func record_endless(summary: Dictionary) -> Dictionary:
	var book := _endless()
	var sec := float(summary.get("survived_sec", 0.0))
	var reached := int(summary.get("ring", EndlessPlan.ring_at(sec)))
	var fresh := sec > endless_best_sec()
	book["best_sec"] = maxf(endless_best_sec(), sec)
	book["best_ring"] = maxi(endless_best_ring(), reached)
	book["plays"] = int(book.get("plays", 0)) + 1
	save_now()
	return { "best_sec": endless_best_sec(), "best_ring": endless_best_ring(), "new_record": fresh }


func _endless() -> Dictionary:
	if not (data.get("endless") is Dictionary):
		data["endless"] = { "best_sec": 0.0, "best_ring": 0, "plays": 0 }
	return data["endless"]


## 우편: 받지 않은 우편 수 (http = 서버가 상태에 담아 준 수, local = 이 기기의 우편함) — 배지의 빨간 점
func mail_unclaimed() -> int:
	return int(data.get("mail_unclaimed", 0))


## 이 기기의 우편함 (local 모드): 기한이 지나지 않았거나 최근에 받은 것, 받지 않은 것 · 새것 먼저
func local_mails() -> Array:
	var now := int(Time.get_unix_time_from_system())
	var keep := now - int(GameDB.bal("mail.keep_claimed_days", 7)) * 86400
	var out := (_mailbox()["items"] as Array).filter(func(m: Dictionary) -> bool:
		return (not bool(m.get("claimed", false)) and int(m.get("expires", 0)) > now) or (bool(m.get("claimed", false)) and int(m.get("claimed_at", 0)) > keep))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.get("claimed", false)) != bool(b.get("claimed", false)):
			return not bool(a.get("claimed", false))
		return int(a["id"]) > int(b["id"]))
	return out


## 새 세이브의 환영 선물 우편 (서버의 새 계정 환영 우편과 같다, 한 번만)
func ensure_welcome_mail() -> void:
	var box := _mailbox()
	if bool(box.get("welcomed", false)):
		return
	box["welcomed"] = true
	var reward: Dictionary = GameDB.bal("mail.welcome", {})
	add_local_mail("welcome", { "key": "mail.welcome.title" }, { "key": "mail.welcome.body" }, reward)


func add_local_mail(kind: String, title: Dictionary, body: Dictionary, reward: Dictionary) -> int:
	var box := _mailbox()
	var id := int(box.get("next_id", 1))
	box["next_id"] = id + 1
	var now := int(Time.get_unix_time_from_system())
	(box["items"] as Array).append({ "id": id, "kind": kind, "title": title, "body": body, "coins": int(reward.get("coins", 0)), "gems": int(reward.get("gems", 0)),
			"tickets": str(reward.get("tickets", "")), "items": str(reward.get("items", "")), "created": now,
			"expires": now + int(reward.get("expire_days", GameDB.bal("mail.expire_days", 30))) * 86400, "claimed": false })
	_count_local_mail()
	save_now()
	return id


## 이 기기의 우편 하나 받기 → { error, coins, gems, tickets, items }. 화면은 Backend.claim_mail 로
func claim_local_mail(mail_id: int) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	for m: Dictionary in _mailbox()["items"]:
		if int(m["id"]) != mail_id:
			continue
		if bool(m.get("claimed", false)):
			return { "error": "already" }
		if int(m.get("expires", 0)) <= now:
			return { "error": "expired" }
		m["claimed"] = true
		m["claimed_at"] = now
		_grant_reward(m)
		for pair: Array in GameDB.shop_items(m):
			gain(str(pair[0]), str(pair[1]))
		_count_local_mail()
		save_now()
		return { "error": "", "coins": int(m.get("coins", 0)), "gems": int(m.get("gems", 0)), "tickets": GameDB.shop_tickets(m), "items": str(m.get("items", "")), "count": 1 }
	return { "error": "not_found" }


func claim_all_local_mail() -> Dictionary:
	var total := { "error": "", "coins": 0, "gems": 0, "tickets": {}, "items": "", "count": 0 }
	for m: Dictionary in local_mails():
		if bool(m.get("claimed", false)):
			continue
		var got := claim_local_mail(int(m["id"]))
		if str(got["error"]) != "":
			continue
		for key: String in ["coins", "gems", "count"]:
			total[key] = int(total[key]) + int(got[key])
		var sum: Dictionary = total["tickets"]
		for pool: Variant in got["tickets"]:
			sum[pool] = int(sum.get(pool, 0)) + int((got["tickets"] as Dictionary)[pool])
		total["items"] = "%s;%s" % [total["items"], got["items"]]
	return total


func _count_local_mail() -> void:
	data["mail_unclaimed"] = local_mails().filter(func(m: Dictionary) -> bool: return not bool(m.get("claimed", false))).size()


func _mailbox() -> Dictionary:
	if not (data.get("mail") is Dictionary):
		data["mail"] = { "items": [], "next_id": 1, "welcomed": false }
	var box: Dictionary = data["mail"]
	if not (box.get("items") is Array):
		box["items"] = []
	return box


func _event(event_id: String) -> Dictionary:
	if not (data.get("events") is Dictionary):
		data["events"] = {}
	var all: Dictionary = data["events"]
	if not (all.get(event_id) is Dictionary):
		all[event_id] = { "progress": {}, "claimed": [], "login": { "count": 0, "last_day": "" } }
	var book: Dictionary = all[event_id]
	if not (book.get("progress") is Dictionary):
		book["progress"] = {}
	if not (book.get("claimed") is Array):
		book["claimed"] = []
	if not (book.get("login") is Dictionary):
		book["login"] = { "count": 0, "last_day": "" }
	return book


func _daily() -> Dictionary:
	var today := Gacha.today()
	var book: Variant = data.get("daily")
	if not (book is Dictionary) or str((book as Dictionary).get("day", "")) != today:
		data["daily"] = { "day": today, "progress": {}, "claimed": [], "chests": [] }
	var daily: Dictionary = data["daily"]
	for key: String in ["progress"]:
		if not (daily.get(key) is Dictionary):
			daily[key] = {}
	for key: String in ["claimed", "chests"]:
		if not (daily.get(key) is Array):
			daily[key] = []
	return daily


func _attendance() -> Dictionary:
	if not (data.get("attendance") is Dictionary):
		data["attendance"] = { "count": 0, "last_day": "" }
	return data["attendance"]


## 서버가 보낸 상태(docs/SERVER.md "상태")를 그대로 받아 적는다 — http 모드에서 서버 값이 진짜다.
## 기기에만 있는 것(설정 · 고른 스테이지 · 장착)은 건드리지 않는다
func apply_server_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	if state.get("wallet") is Dictionary:
		for key: String in CURRENCIES:
			data["wallet"][key] = int((state["wallet"] as Dictionary).get(key, 0))
	var book := _gacha_for_write()
	var server_gacha: Dictionary = state.get("gacha", {}) if state.get("gacha") is Dictionary else {}
	for key: String in ["owned", "pity", "free", "tickets"]:
		if server_gacha.get(key) is Dictionary:
			book[key] = LoadoutSync.whole(server_gacha[key]) if key != "free" else (server_gacha[key] as Dictionary).duplicate(true)
	if state.get("enhance") is Dictionary:
		var server_enhance: Dictionary = state["enhance"]
		data["enhance"] = { "levels": LoadoutSync.whole(server_enhance.get("levels", {})), "spent": LoadoutSync.whole(server_enhance.get("spent", {})), "aura": LoadoutSync.whole(server_enhance.get("aura", {})) }
	if state.get("story") is Dictionary:
		var story := _story()
		var server_story: Dictionary = state["story"]
		story["stars"] = LoadoutSync.whole(server_story.get("stars", {}))
		story["chests"] = LoadoutSync.whole(server_story.get("chests", {}))
	if state.get("shop") is Dictionary:
		var server_shop: Dictionary = state["shop"]
		data["shop"] = { "bought": LoadoutSync.whole(server_shop.get("bought", {})), "perks": (server_shop.get("perks", []) as Array).duplicate() }
	if state.get("stats") is Dictionary:
		data["stats"] = (state["stats"] as Dictionary).duplicate(true)
	if state.get("raid") is Dictionary:
		data["raid"] = (state["raid"] as Dictionary).duplicate(true)
	if state.get("endless") is Dictionary:
		var server_endless: Dictionary = state["endless"]
		data["endless"] = { "best_sec": float(server_endless.get("best_sec", 0.0)), "best_ring": int(server_endless.get("best_ring", 0)), "plays": int(server_endless.get("plays", 0)) }
	if state.has("mail_unclaimed"):
		data["mail_unclaimed"] = int(state["mail_unclaimed"])
	if state.get("events") is Dictionary:
		var all: Dictionary = {}
		for eid: Variant in state["events"]:
			var server_event: Dictionary = (state["events"] as Dictionary)[eid]
			var login: Dictionary = server_event.get("login", {}) if server_event.get("login") is Dictionary else {}
			all[str(eid)] = { "progress": LoadoutSync.whole(server_event.get("progress", {})), "claimed": (server_event.get("claimed", []) as Array).map(func(v: Variant) -> String: return str(v)),
					"login": { "count": int(login.get("count", 0)), "last_day": str(login.get("last_day", "")) } }
		data["events"] = all
	if state.get("daily") is Dictionary:
		var server_daily: Dictionary = state["daily"]
		data["daily"] = { "day": str(server_daily.get("day", "")), "progress": LoadoutSync.whole(server_daily.get("progress", {})),
				"claimed": (server_daily.get("claimed", []) as Array).map(func(v: Variant) -> String: return str(v)), "chests": LoadoutSync.whole(server_daily.get("chests", [])) }
	if state.get("attendance") is Dictionary:
		var server_att: Dictionary = state["attendance"]
		data["attendance"] = { "count": int(server_att.get("count", 0)), "last_day": str(server_att.get("last_day", "")) }
	if state.get("nickname") is String:
		data["nickname"] = str(state["nickname"])
	Gacha.server_day = str(state.get("day", ""))
	save_now()
	for key: String in CURRENCIES:
		currency_changed.emit(key, currency(key))
	server_state_applied.emit()

