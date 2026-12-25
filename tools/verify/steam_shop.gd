## 스팀판의 상점(뽑기 · 보급소)을 네 언어 · 가로와 세로로 찍는다 → evidence/steam_shop/<이름>/ (`-- <이름> [quick]`, quick = 한국어만). 세이브는 따로.
extends Node

const VIEWS: Array[Vector2i] = [Vector2i(2276, 1280), Vector2i(1707, 960), Vector2i(720, 1280)]

var _screen := SubViewport.new()
var _dir := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = "res://evidence/steam_shop/%s/" % (args[0] if not args.is_empty() else "now")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Edition.steam = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://steam_shop_preview.json")
	Gacha.date_override = "2026-12-17"
	for lang: String in (["ko"] if "quick" in args else ["ko", "en", "ja", "zh"]):
		for view: Vector2i in VIEWS:
			_screen.size = view
			Profile.data = Profile.DEFAULTS.duplicate(true)
			Profile.set_setting("language", lang)
			Profile.data.wallet = { "gems": 350, "coins": 570000 }
			var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
			lobby.enter({ "tab": "gacha" })
			_screen.add_child(lobby)
			await get_tree().create_timer(0.6).timeout
			lobby.consent.hide()
			lobby._attendance.hide()
			for section: String in ShopPage.SECTIONS.filter(Edition.has_section):
				lobby._shop_page.show_section(section)
				await get_tree().create_timer(0.5).timeout
				_screen.get_texture().get_image().save_png(_dir + "%s_%d_%s.png" % [lang, view.x, section])
			lobby.queue_free()
			await get_tree().process_frame
	print("steam_shop: ", ProjectSettings.globalize_path(_dir))
	get_tree().quit()
