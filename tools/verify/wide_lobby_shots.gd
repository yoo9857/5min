## 가로 화면의 로비 탭을 여러 화면비로 찍는다 (한 번에 1분 안쪽). 사용: -- <폴더> [언어] [너비x높이 ...] [hero] [shop] [weapon] [tower] [battle]
## iphone = 아이폰 16 의 노치 · 홈 막대 여백을 흉내 낸다, turned = 세로로 연 로비를 가로로 돌려서 찍는다
## 탭을 적지 않으면 캐릭터 · 상점만
extends Node

const SIZES: Array[String] = ["2276x1280", "2844x1280", "1707x1280"]
## 멈춰도 이 시간 뒤에는 스스로 끝난다
const LIMIT_SEC := 50.0
const LateArt := preload("res://game/ui/late_art.gd")
var _screen := SubViewport.new()
var _dir := ""


func _ready() -> void:
	get_tree().create_timer(LIMIT_SEC).timeout.connect(func() -> void:
		push_error("wide_lobby: 시간 초과")
		get_tree().quit(2))
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 and args[0].is_valid_filename() else "current"
	var lang := args[1] if args.size() > 1 else "ko"
	var sizes: Array[String] = []
	for i: int in range(2, args.size()):
		if not args[i].contains("x"):
			continue
		sizes.append(args[i])
	if "iphone" in args:
		SafeArea.pretend = { "short": 393.0, "top": 59.0, "bottom": 34.0, "side": 59.0, "wide_bottom": 21.0 }
	if sizes.is_empty():
		sizes = SIZES.duplicate()
	_dir = "res://evidence/wide_lobby/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	GameDB.balance["gacha"]["own_everything"] = false
	Profile.unlock_all = false
	for text: String in sizes:
		var wh := text.split("x")
		_screen.size = Vector2i(int(wh[0]), int(wh[1]))
		await _lobby(lang, "%s_%s_" % [lang, text])
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	print("wide_lobby: ", ProjectSettings.globalize_path(_dir), " errors=", GameLog.error_count)
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


func _lobby(lang: String, prefix: String) -> void:
	Profile.open("user://wide_lobby_%d.json" % Time.get_ticks_usec())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.wallet = { "coins": 6400, "gems": 1500 }
	Profile.set_setting("language", lang)
	for id: String in GameDB.classes:
		if id not in ["warlock", "frost_witch", "paladin", "druid"]:
			Profile.gain("character", id)
	for id: String in ["obsidian_greatsword", "royal_blade", "starlight_staff", "venom_kris", "dragon_lance"]:
		Profile.gain("weapon", id)
	Profile.set_enhance_level("weapon", "obsidian_greatsword", 3)
	for id: String in ["weapon_cannon", "weapon_stargazer", "weapon_pinwheel", "weapon_sunprism", "weapon_firefly", "weapon_crystal", "body_frost", "body_fire", "rune_paw", "base_stone"]:
		Profile.gain("part", id)
	Profile.select_class("swordsman")
	Profile.set_enhance_level("character", "swordsman", 2)
	Profile.set_enhance_level("character", "berserker", 4)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "character" })
	var shape := _screen.size
	if "turned" in OS.get_cmdline_user_args():
		_screen.size = Vector2i(720, 1560)
	_screen.add_child(lobby)
	await get_tree().process_frame
	_screen.size = shape
	lobby._attendance.hide()
	lobby.consent.hide()
	var picked := Array(OS.get_cmdline_user_args()).filter(func(arg: String) -> bool: return arg in ["hero", "shop", "weapon", "tower", "battle"])
	if picked.is_empty() or "hero" in picked:
		await _heroes(lobby, prefix)
	if picked.is_empty() or "shop" in picked:
		await _shop(lobby, prefix)
	if "weapon" in picked:
		await _weapons(lobby, prefix)
	if "tower" in picked:
		await _towers(lobby, prefix)
	if "battle" in picked:
		await _story(lobby, prefix)
	lobby.queue_free()
	for i: int in 3:
		await get_tree().process_frame


func _heroes(lobby: Lobby, prefix: String) -> void:
	var page := lobby._character_page
	await _shot(prefix + "hero_open")
	page.view("berserker")
	await _shot(prefix + "hero_compare")
	page.show_skills(true)
	await _shot(prefix + "hero_skills")
	page.show_skills(false)
	page.open_art()
	await get_tree().create_timer(0.5).timeout
	await _shot(prefix + "hero_art")
	page.gallery.shut()
	page.view("frost_witch")
	await _shot(prefix + "hero_locked")


func _shop(lobby: Lobby, prefix: String) -> void:
	lobby.select_tab("gacha", false)
	var shop := lobby._shop_page
	for section: String in ShopPage.SECTIONS:
		shop.show_section(section)
		await _shot(prefix + "shop_" + section)
	shop.ask_purchase("hero_bundle")
	await _shot(prefix + "shop_review")
	shop.go_back()
	shop.show_section("gacha")
	shop.gacha.home.carousel.go(2)
	await _shot(prefix + "pool_banner")
	shop.gacha.animate_switch = false
	for pool: String in ["character", "weapon"]:
		shop.gacha.open_pool(pool)
		await _shot(prefix + "pool_" + pool)
	shop.gacha.open_rates()
	await _shot(prefix + "pool_rates")
	shop.gacha.close_rates()


func _weapons(lobby: Lobby, prefix: String) -> void:
	lobby.select_tab("weapon", false)
	var page := lobby._weapon_page
	await _shot(prefix + "weapon_open")
	page.view("obsidian_greatsword")
	await _shot(prefix + "weapon_compare")
	page._info.show_skills(true)
	await _shot(prefix + "weapon_skills")
	page._info.show_skills(false)
	page._open_menu()
	await _shot(prefix + "weapon_menu")
	page._close_menu()
	page.view("dawn_saber")
	await _shot(prefix + "weapon_locked")
	WeaponPage.Layout.Spread.expand(page.shelf, true)
	await _shot(prefix + "weapon_all")
	WeaponPage.Layout.Spread.expand(page.shelf, false)


func _towers(lobby: Lobby, prefix: String) -> void:
	lobby.select_tab("tower", false)
	var page := lobby._tower_page
	await _shot(prefix + "tower_open")
	page.open_sheet("base_stone")
	await _shot(prefix + "tower_base")
	page.open_sheet("weapon_cannon")
	await _shot(prefix + "tower_compare")
	page.close_sheet()
	page.show_recipes()
	await _shot(prefix + "tower_journal")
	page.equip("body_fire")
	for i: int in 200:
		if not page._assembly.is_busy():
			break
		await get_tree().process_frame
	page.equip("weapon_cannon")
	for i: int in 200:
		if not page._assembly.is_busy():
			break
		await get_tree().process_frame
	await _shot(prefix + "tower_combo")
	page.show_recipes()
	await _shot(prefix + "tower_book")
	page.leaf.pick_recipe("dragon_breath")
	await _shot(prefix + "tower_recipe")
	page.select_slot("body")
	page.leaf._offer_sorts()
	await _shot(prefix + "tower_sort")
	page.leaf.fold()


func _story(lobby: Lobby, prefix: String) -> void:
	lobby.select_tab("battle", false)
	var page := lobby._battle_page
	var world := page.stage_map
	await _shot(prefix + "battle_new")
	for at: int in 4:
		Profile.record_stage(GameDB.stage_ids("forest")[at], true, 3 if at < 3 else 2)
	page.celebrate(GameDB.stage_ids("forest")[3])
	world._cele["t"] = world._phase_end(1) - 0.05
	await _shot(prefix + "battle_celebrate")
	world.finish_celebration()
	page.refresh()
	page.refresh_badges()
	await _settle(world)
	await _shot(prefix + "battle_mid")
	page._change_section(1)
	await _shot(prefix + "battle_plot")
	page._change_section(2)
	await _shot(prefix + "battle_hero")
	page._step_chapter(1)
	await _shot(prefix + "battle_locked")
	for id: String in GameDB.stage_ids("forest"):
		Profile.record_stage(id, true, 3)
	for id: String in GameDB.stage_ids("pass").slice(0, 6):
		Profile.record_stage(id, true, 2)
	page.refresh()
	page.refresh_badges()
	await _settle(world)
	await _shot(prefix + "battle_pass")
	page.select_stage("forest_10")
	Profile.record_endless({ "survived_sec": 372.0, "ring": 4 })
	page.refresh_badges()
	await _settle(world)
	await _shot(prefix + "battle_boss")


## 지도가 고른 깃발까지 다 따라간 자리에서 찍는다
func _settle(world: StageMap) -> void:
	await get_tree().process_frame
	world._hero_at = -1.0
	world._place_hero(0.0)
	world._follow_t = 0.0
	if world.scroll != null:
		world.scroll.scroll_vertical = int(world.follow_target())


func _shot(label: String) -> void:
	for i: int in 24:
		await get_tree().process_frame
	for i: int in 240:
		if LateArt._jobs.is_empty():
			break
		await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := _screen.get_texture().get_image()
	image.save_jpg(_dir + label + ".jpg", 0.93)
