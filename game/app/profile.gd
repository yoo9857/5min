## 플레이어 프로필 (autoload Profile): 설정 · 누적 기록 · 마지막으로 고른 직업 · 재화(코인·보석). user://profile.json (SaveStore).
## 값이 바뀌면 바로 저장하고, 저장이 실패하면 dirty 로 남겨 앱이 백그라운드로 가거나 닫힐 때 한 번 더 시도한다.
## 세이브가 깨져 백업·기본값으로 시작했으면 recovered_notice 에 안내 문구를 남긴다 (로비가 한 번 보여 준다).
extends Node

const TAG := "Profile"
const PATH := "user://profile.json"
const VERSION := 1
const DEFAULTS := {
	"settings": { "volume": 0.8, "vibration": true },
	"stats": { "plays": 0, "wins": 0, "best_sec": 0.0, "total_kills": 0, "total_gold": 0 },
	"selected_class": "",
	"wallet": { "coins": 0, "gems": 0 },
	"heroes": {},
	"hero_deck": [],
	"weapons": {},
}
## 재화: coins = 판에서 번 골드가 쌓인 것 (강화·상점용), gems = 유료 재화
const CURRENCIES: Array[String] = ["coins", "gems"]
## 진동 길이 (ms) — 용사가 맞았을 때
const HIT_VIBRATE_MS := 40

signal currency_changed(key: String, amount: int)

var data: Dictionary = {}
var store: SaveStore
var recovered_notice := ""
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


## 고른 직업 (없거나 사라진 직업이면 직업 표의 첫 번째)
func selected_class() -> String:
	var id := str(data.get("selected_class", ""))
	if GameDB.classes.has(id):
		return id
	return str(GameDB.classes.keys()[0]) if not GameDB.classes.is_empty() else ""


func select_class(id: String) -> void:
	if not GameDB.classes.has(id):
		GameLog.warn(TAG, "없는 직업 '%s' 선택 무시" % id)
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


## 히어로 타워의 장착 부품 { base, body, weapon, rune }. 저장된 게 없거나 사라진 부품이면 그 타워의 처음 부품.
func hero_parts(hero_id: String) -> Dictionary:
	var hero: Dictionary = GameDB.hero_towers.get(hero_id, {})
	var saved: Dictionary = (data["heroes"] as Dictionary).get(hero_id, {})
	var out := {}
	for slot: String in TowerCraft.SLOTS:
		var pid := str(saved.get(slot, ""))
		var part: Dictionary = GameDB.tower_parts.get(pid, {})
		out[slot] = pid if str(part.get("slot", "")) == slot else str(hero.get(slot, ""))
	return out


## 부위가 맞는 부품만 끼운다. 바뀌었으면 저장하고 true.
func equip_part(hero_id: String, slot: String, part_id: String) -> bool:
	var part: Dictionary = GameDB.tower_parts.get(part_id, {})
	if not GameDB.hero_towers.has(hero_id) or str(part.get("slot", "")) != slot:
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


## 용사(직업)가 장착한 무기 id ("" = 기본 무기). 사라졌거나 다른 용사 전용이면 "".
func weapon_of(class_id: String) -> String:
	var id := str((data["weapons"] as Dictionary).get(class_id, ""))
	var w: Dictionary = GameDB.weapons.get(id, {})
	return id if str(w.get("class", "")) == class_id else ""


## 용사가 지금 손에 든 무기 id: 장착한 무기, 없으면 그 직업의 기본 무기
func worn_weapon(class_id: String) -> String:
	return HeroLook.worn(class_id, weapon_of(class_id))


## 무기 장착 (그 용사 전용만). weapon_id "" 또는 기본 무기 = 해제. 바뀌었으면 저장하고 true.
func equip_weapon(class_id: String, weapon_id: String) -> bool:
	if weapon_id != "" and str((GameDB.weapons.get(weapon_id, {}) as Dictionary).get("class", "")) != class_id:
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


func _apply_settings() -> void:
	var bus := AudioServer.get_bus_index("Master")
	var vol := clampf(float(setting("volume")), 0.0, 1.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(vol) if vol > 0.0 else -80.0)
	AudioServer.set_bus_mute(bus, vol <= 0.0)


func _notification(what: int) -> void:
	if _dirty and (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST):
		save_now()
