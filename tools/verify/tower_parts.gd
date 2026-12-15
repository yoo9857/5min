## 실제 조립 부품과 뽑기 검증. CSV 빌드와 그림 임포트 후에 실행한다.
## godot --headless --path . res://tools/verify/tower_parts.tscn
extends Node

const COUNT := 13
const ORIGINAL := [
	"base_oak", "base_stone", "base_crystal", "body_fire", "body_frost", "body_storm",
	"weapon_crossbow", "weapon_cannon", "weapon_crystal", "rune_chain", "rune_blast", "rune_crit",
]
const DIRS := ["s", "se", "e", "ne", "n"]
const FRAMES := [2, 1, 0, 1, 2, 3, 4, 3]
const LANGUAGES := ["ko", "en", "ja", "zh"]
const OFF_SEASON := "2000-01-01"

var _issues: Array[String] = []
var _slots := { "base": [], "body": [], "weapon": [], "rune": [] }
var _images := {}
var _hashes := {}
var _new: Array[String] = []
var _checked := 0
var _invalid_stats := 0
var _invalid_layouts := 0
var _equipped := 0
var _draws := 0
var _weights := { "rare": 0.0, "epic": 0.0 }


func _ready() -> void:
	_issues.append_array(GameDB.load_errors)
	Gacha.date_override = OFF_SEASON
	_catalog()
	_pool()
	if GameDB.hero_towers.has("guardian"):
		_acquisition()
		_combinations()
	else:
		_issues.append("guardian 타워 누락")
	var counts := {}
	for slot: String in TowerCraft.SLOTS:
		counts[slot] = _slots[slot].size()
	var result := { "slots": counts, "images": _images.size(), "new_parts": _new.size(),
			"draws": _draws, "new_equipped": _equipped, "weights": _weights, "locales": LANGUAGES,
			"combinations": _checked, "invalid_stats": _invalid_stats, "invalid_layouts": _invalid_layouts,
			"issues": _issues, "errors_logged": GameLog.error_count }
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	var dir := "res://evidence/tower_parts_%s/" % stamp
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var err := JsonIO.write(dir + "summary.json", result, false)
	if err != "":
		GameLog.error("Verify", err)
	GameLog.info("Verify", "%s %s" % [dir, JSON.stringify(result)])
	get_tree().quit(0 if _issues.is_empty() and GameLog.error_count == 0 else 1)


func _expect(ok: bool, problem: String) -> void:
	if not ok:
		_issues.append(problem)


## 배율은 1, 덧셈은 0을 기준으로 증감을 판별한다. 수치나 표기 순서만 다르면 같은 효과다.
func _shape(part: Dictionary) -> String:
	var signature := PackedStringArray()
	for mod: Dictionary in TowerCraft.parse_mods(str(part["mods"])):
		var delta := float(mod["value"]) - (1.0 if mod["op"] == "mul" else 0.0)
		if not is_zero_approx(delta):
			signature.append("%s/%d" % [mod["stat"], int(signf(delta))])
	signature.sort()
	return ";".join(signature)


func _catalog() -> void:
	var table := JsonIO.read(GameDB.GENERATED_DIR + "texts.json")
	var texts: Dictionary = table["data"] if table["data"] is Dictionary else {}
	_expect(not texts.is_empty(), "번역 표 로드 실패 " + str(table["error"]))
	var profiles := {}
	var names := {}
	var seen := {}
	for code: String in LANGUAGES:
		_expect(code in GameDB.locales(), "지원 언어 누락 " + code)
	for id: String in ORIGINAL:
		_expect(GameDB.tower_parts.has(id), "기존 부품 누락 " + id)
	for id: String in GameDB.tower_parts:
		var part: Dictionary = GameDB.tower_parts[id]
		var slot := str(part["slot"])
		_expect(id != "" and not seen.has(id) and id == str(part["id"]), "부품 ID 중복·불일치 " + id)
		seen[id] = true
		if not _slots.has(slot):
			_issues.append("알 수 없는 부위 " + id)
			continue
		_slots[slot].append(id)
		if id not in ORIGINAL:
			_new.append(id)
		var signature := _shape(part)
		_expect(not signature.is_empty(), "효과 없는 부품 " + id)
		var other := str(profiles.get(signature, ""))
		var original_pair: bool = id in ORIGINAL and other in ORIGINAL and GameDB.tower_parts[other]["slot"] != slot
		_expect(other.is_empty() or original_pair, "같은 효과 %s / %s (%s)" % [other, id, signature])
		profiles[signature] = id
		for field: String in ["name", "desc"]:
			var key := "part.%s.%s" % [id, field]
			var row: Dictionary = texts.get(key, {})
			for code: String in LANGUAGES:
				var value := str(row.get(code, "")).strip_edges()
				_expect(value != "" and value != key, "번역 누락 %s %s" % [key, code])
				if field == "name":
					var name_key := code + ":" + value
					_expect(not names.has(name_key), "이름 중복 %s / %s (%s)" % [names.get(name_key, ""), id, code])
					names[name_key] = id
		_art(id, slot)
	for slot: String in TowerCraft.SLOTS:
		_expect(_slots[slot].size() == COUNT, "%s 부품 %d개, 기대 %d개" % [slot, _slots[slot].size(), COUNT])
	_expect(seen.size() == 4 * COUNT and _new.size() == 40, "전체 52개, 새 부품 40개 필요")
	_expect(_images.size() == 9 * COUNT, "그림 %d장, 기대 %d장" % [_images.size(), 9 * COUNT])
	for i: int in FRAMES.size():
		var v := Vector2.RIGHT.rotated(PI * i / 4.0)
		var index := TowerArt.dir_index(Vector3(v.x, 0.0, v.y))
		_expect(index == i and TowerArt.DIR_FRAMES[index] == [FRAMES[i], i in [3, 4, 5]], "방향·반전 오류 %d" % i)


func _art(id: String, slot: String) -> void:
	var entry: Dictionary = TowerArt.meta().get(id, {})
	if entry.is_empty():
		_issues.append("조립 그림 정보 누락 " + id)
		return
	var files: Array = entry.get("files", [])
	_expect(TowerArt.art_id(id) == id and entry.get("slot") == slot, "전용 그림·부위 확인 " + id)
	_expect(files.size() == (5 if slot == "weapon" else 1), "그림 개수 오류 " + id)
	if slot == "weapon":
		_expect(entry.get("dirs") == DIRS and entry.get("mount_x", []).size() == 5 and entry.get("sizes", []).size() == 5,
				"방향별 크기·회전축 누락 " + id)
	for frame: int in files.size():
		var tex := TowerArt.texture(id, frame)
		_image(str(files[frame]), tex, id)
		if tex == null:
			continue
		var size: Array = entry.get("size", [])
		if slot == "weapon" and frame < entry.get("sizes", []).size() and frame < entry.get("mount_x", []).size():
			size = entry["sizes"][frame]
			var mount := float(entry["mount_x"][frame])
			_expect(mount >= 0 and mount <= tex.get_width() and is_equal_approx(TowerArt.mount_offset(id, frame, true),
					-TowerArt.mount_offset(id, frame, false)), "회전축 오류 " + str(files[frame]))
		_expect(_size_matches(size, tex), "그림 크기 불일치 " + str(files[frame]))
	if slot == "body":
		var front := TowerArt.front_texture(id)
		_image(str(entry.get("front", "")), front, id)
		if front != null:
			_expect(_size_matches(entry.get("size", []), front), "몸체 앞면 크기 불일치 " + id)


func _size_matches(size: Array, tex: Texture2D) -> bool:
	return size.size() == 2 and int(size[0]) == tex.get_width() and int(size[1]) == tex.get_height()


func _image(file: String, tex: Texture2D, id: String) -> void:
	if file.is_empty():
		_issues.append("그림 경로 누락 " + id)
		return
	var path := (TowerArt.PARTS_DIR + file).simplify_path()
	_expect(not _images.has(path.to_lower()), "그림 경로 중복 " + file)
	_images[path.to_lower()] = id
	if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0 or tex.resource_path != path:
		_issues.append("그림 로드 실패 %s / %s" % [id, file])
		return
	var digest := FileAccess.get_sha256(path)
	_expect(digest != "" and not _hashes.has(digest), "그림 내용 중복 %s / %s" % [_hashes.get(digest, ""), file])
	_hashes[digest] = file


func _pool() -> void:
	_expect(Gacha.season().is_empty(), "일반 확률 검증일에 픽업이 존재함")
	var entries := {}
	for row: Dictionary in Gacha.rows("part"):
		var id := str(row["item"])
		var rarity := str(row["rarity"])
		var part: Dictionary = GameDB.tower_parts.get(id, {})
		_expect(not entries.has(id) and part.get("rarity") == rarity and float(row["weight"]) > 0.0, "뽑기 중복·등급·가중치 오류 " + id)
		entries[id] = true
		_weights[rarity] = float(_weights.get(rarity, 0.0)) + float(row["weight"])
	for id: String in GameDB.tower_parts:
		_expect(entries.has(id), "뽑기 누락 " + id)
	var rates := Gacha.rarity_rates("part")
	_expect(rates.size() == 2 and is_equal_approx(float(rates.get("rare", 0)), 84.0)
			and is_equal_approx(float(rates.get("epic", 0)), 16.0), "비시즌 확률 84:16 불일치 " + str(rates))


## 전용 임시 세이브에서 고정 시드로 실제 로컬 뽑기를 반복한다. 유저 저장소와 서버는 바꾸지 않는다.
func _acquisition() -> void:
	var path := "user://verify_tower_parts_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	Profile.open(path)
	Profile.unlock_all = false
	GameDB.balance["gacha"]["own_everything"] = false
	var expected := Profile.hero_parts("guardian")
	var pending := {}
	for id: String in GameDB.tower_parts:
		if id in ORIGINAL and id in expected.values():
			continue
		_expect(not Profile.has("part", id), "획득 전 잠금 오류 " + id)
		pending[id] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5213
	Profile.add_tickets("part", 2000)
	while _draws < 2000 and not pending.is_empty():
		var result := Gacha.pull("part", Gacha.ten_count(), rng)
		if result["error"] != "" or result["items"].is_empty():
			_issues.append("검증용 부품 뽑기 실패")
			break
		_draws += result["items"].size()
		for got: Dictionary in result["items"]:
			var id := str(got["item"])
			if not pending.erase(id):
				continue
			var slot := str(GameDB.tower_parts[id]["slot"])
			if got["new"] and Profile.has("part", id) and Profile.equip_part("guardian", slot, id) and Profile.hero_parts("guardian")[slot] == id:
				if id in _new:
					_equipped += 1
				expected[slot] = id
			else:
				_issues.append("획득 후 장착 실패 " + id)
	_expect(pending.is_empty(), "뽑지 못한 부품 " + str(pending.keys()))
	_expect(_equipped == _new.size(), "새 부품 장착 %d/%d" % [_equipped, _new.size()])
	Profile.open(path)
	_expect(Profile.hero_parts("guardian") == expected, "저장 후 장착 불일치")
	for id: String in _new:
		_expect(Profile.owned("part", id) > 0, "저장 후 보유 수 오류 " + id)
	for suffix: String in ["", SaveStore.BACKUP_SUFFIX, SaveStore.TEMP_SUFFIX]:
		if FileAccess.file_exists(path + suffix):
			_expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix)) == OK, "임시 세이브 정리 실패")


func _combinations() -> void:
	var rules: Dictionary = GameDB.bal("towers", {})
	var hero: Dictionary = GameDB.hero_towers["guardian"]
	for base: String in _slots["base"]:
		for body: String in _slots["body"]:
			for weapon: String in _slots["weapon"]:
				for rune: String in _slots["rune"]:
					var parts := { "base": base, "body": body, "weapon": weapon, "rune": rune }
					var raw := TowerCraft.tower_def("guardian", hero, parts, GameDB.tower_parts, GameDB.part_sets)
					var stats := UpgradeSystem.compute(raw, [], rules)
					_checked += 1
					if not _valid_stats(raw, stats):
						if _invalid_stats < 3:
							_issues.append("능력치 오류 " + str(parts))
						_invalid_stats += 1
					if TowerArt.total_height(parts) <= 0.0:
						if _invalid_layouts < 3:
							_issues.append("조립 그림 오류 " + str(parts))
						_invalid_layouts += 1
	_expect(_checked == COUNT ** 4, "전체 조합 검사 %d개" % _checked)


func _valid_stats(raw: Dictionary, stats: Dictionary) -> bool:
	for stat: String in TowerCraft.STATS:
		if not is_finite(float(raw[stat])) or not is_finite(float(stats[stat])) or float(stats[stat]) < 0.0:
			return false
	if stats["attack"] == "heal":
		if stats["heal"] <= 0.0:
			return false
	elif stats["attack"] == "slow":
		if stats["slow_ratio"] <= 0.0 or stats["slow_sec"] <= 0.0:
			return false
	elif stats["damage"] <= 0.0:
		return false
	if stats["attack"] == "splash" and stats["splash"] <= 0.0:
		return false
	if stats["attack"] == "beam" and stats["ramp"] <= 0.0:
		return false
	return stats["attack"] in TowerCraft.ATTACKS and stats["interval"] >= UpgradeSystem.MIN_INTERVAL \
			and stats["range"] >= UpgradeSystem.RANGE_LIMIT.x and stats["range"] <= UpgradeSystem.RANGE_LIMIT.y \
			and stats["slow_ratio"] <= UpgradeSystem.MAX_SLOW and stats["splash"] <= UpgradeSystem.MAX_SPLASH \
			and stats["ramp"] <= UpgradeSystem.MAX_RAMP \
			and stats["extra_targets"] == clampi(int(raw["extra_targets"]), 0, UpgradeSystem.MAX_EXTRA_TARGETS) \
			and is_equal_approx(float(stats["crit_chance"]), clampf(float(raw["crit_chance"]), 0.0, UpgradeSystem.MAX_CRIT))
