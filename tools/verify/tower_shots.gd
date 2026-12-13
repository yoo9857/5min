## 타워 탭 실행 검증: 부품을 100개 넘게 넣은 상태에서 보관함을 찍는다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/tower_shots.tscn
## 결과: evidence/tower_<날짜_시각>/ (real · many · scrolled · filter · sheet · equipped · empty .png, summary.json)
## 가짜 부품은 진짜 부품을 복제해 등급 · 수치만 바꾼 것 (그림은 원본 것, 저장 데이터는 건드리지 않는다)
extends Node

const FAKES := 400

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []
var _problems: Array[String] = []


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/tower_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_tower.json")
	Profile.data["heroes"] = {}
	Profile.data["presets"] = {}
	Profile.save_now()
	var lobby := await _lobby()
	await _shot("real")
	lobby.queue_free()
	add_fakes(FAKES)
	lobby = await _lobby()
	var page: TowerPage = lobby._tower_page
	_expect(page._grid.item_count() > 20 and page._grid.live_cells() < page._grid.item_count(), "부품이 많아도 칸은 화면만큼만 (%d / %d)" % [page._grid.live_cells(), page._grid.item_count()])
	await _shot("many")
	page._grid.scroll.scroll_vertical = 900
	await _shot("scrolled")
	page._grid.scroll.scroll_vertical = 0
	page.set_filter("epic", false)
	await _shot("filter")
	page.set_filter("", true)
	await _shot("combo_only")
	page.set_filter("", false)
	page.set_sort("rarity")
	await _shot("sort_rarity")
	page.set_sort("recommend")
	var pick := "weapon_cannon"
	page.open_sheet(pick)
	await _shot("sheet")
	page.equip(pick)
	var waited := 0.0
	while not page._combo_fx.is_playing() and waited < 3.0:
		await _wait(0.05)
		waited += 0.05
	await _wait(0.12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "combo_burst.png")
	await _wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + "combo_slam.png")
	_shots.append_array(["combo_burst", "combo_slam"])
	await _wait(2.0)
	await _shot("equipped")
	page.set_filter("legend", true)
	await _shot("empty")
	page.select_slot("rune")
	page.set_filter("", false)
	await _shot("rune")
	page.select_preset(1)
	page.auto_equip()
	await _wait(0.8)
	await _shot("auto_set2")
	lobby.select_tab("weapon", false)
	await _shot("tab_weapon")
	lobby.select_tab("character", false)
	await _shot("tab_character")
	var result := { "shots": _shots, "problems": _problems, "errors_logged": GameLog.error_count - _errors_before, "parts": GameDB.tower_parts.size() }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "타워 탭 증거 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().quit(0 if result["errors_logged"] == 0 and _problems.is_empty() else 1)


## 진짜 부품을 돌아가며 복제해 count 개를 더한다 (등급 · 수치를 조금씩 바꿈)
static func add_fakes(count: int) -> void:
	var originals: Array = GameDB.tower_parts.keys()
	var rarities: Array[String] = ["common", "common", "rare", "rare", "epic", "legend"]
	for i: int in count:
		var source := str(originals[i % originals.size()])
		var part: Dictionary = (GameDB.tower_parts[source] as Dictionary).duplicate()
		part["id"] = "%s_x%03d" % [source, i]
		part["art"] = TowerArt.art_id(source)
		part["rarity"] = rarities[(i * 7) % rarities.size()]
		part["name"] = "%s %d" % [part["name"], i + 2]
		if str(part["slot"]) != "weapon":
			part["mods"] = "damage*%.2f" % (0.8 + 0.05 * (i % 12))
		GameDB.tower_parts[part["id"]] = part


func _lobby() -> Node:
	var lobby: Node = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({ "tab": "tower" })
	add_child(lobby)
	await _wait(0.8)
	return lobby


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)
		GameLog.error("Verify", "기대와 다름: " + what)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await _wait(0.35)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	_shots.append(label)
