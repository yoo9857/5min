## 테스트 프로필에서 실제 로비의 슬롯·비교·장착 버튼과 같은 경로로 부품 4종, 서로 다른 두 조합을 촬영한다.
## 등급 견본은 같은 석궁의 렌더링 정보만 바꾼다. 실제 부품 데이터와 획득 확률은 바꾸지 않는다.
extends Node

const Forge := preload("res://game/app/pages/tower_skin.gd")
var _view := SubViewport.new()
var _lobby: Lobby
var _page: TowerPage
var _dir := ""
var _frames := 0
var _step := 2
var _checks := 0
var _errors: Array[String] = []
var _cuts := {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_step = 1 if "film" in args else 2
	var folder := args[0] if not args.is_empty() and args[0].is_valid_filename() else "forge"
	_dir = "res://evidence/tower_lab/" + folder + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://forge_gallery.json")
	Profile.unlock_all = true
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language","ko")
	Profile.data.wallet = {"coins":153700,"gems":8300}
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.size = Vector2i(720,1280)
	add_child(_view)
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({"tab":"tower"})
	_view.add_child(_lobby)
	_lobby._attendance.hide()
	_lobby.consent.hide()
	_page = _lobby._tower_page
	await _settle(12)
	await _photo("inventory")
	await _tiers()
	if "fast" not in args:
		await _change("base_crystal",false)
		await _change("rune_crit",false)
	await _change("weapon_cannon",true)
	await _change("body_frost",false)
	await _change("weapon_crystal",true)
	await _photo("done")
	_cuts["recommend"] = _frames
	await _record(18)
	_page._preset_button.pressed.emit()
	await _settle(3)
	await _press(_page._auto,"auto_down")
	_check(_page._assembly._cascade>=0. and not _page._assembly.is_busy(),"recommend input")
	await _record(38)
	_check(_page._assembly._cascade<0. and _page._assembly._equipped==Profile.hero_parts(_page.hero_id),"recommend settled")
	await _record(150)
	await _recipes()
	_page._filter_button.pressed.emit()
	await _settle(3)
	await _press(_page._chips.epic,"epic_down")
	await _settle(5)
	_check(_page._rarity=="epic","rank chosen")
	await _photo("epic_active")
	await _press(_page._chips[""],"all_down")
	_check(_page._rarity.is_empty(),"rank clear")
	_page.select_slot("rune")
	var next := "rune_blast" if Profile.hero_parts(_page.hero_id).rune!="rune_blast" else "rune_crit"
	_check(_page.equip(next),"leave while swapping")
	await _settle(8)
	_lobby.select_tab("weapon",false)
	_check(not _page._assembly.is_busy() and not _page._combo_fx.is_playing(),"suspend")
	_lobby.select_tab("tower",false)
	await _settle(10)
	_check(_page._assembly._equipped==Profile.hero_parts(_page.hero_id),"resume")
	await _recycle()
	_lobby.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var report := {"frames":_frames,"fps":60.0/_step,"checks":_checks,"issues":_errors,"cuts":_cuts}
	JsonIO.write(_dir+"summary.json",report,false)
	print("forge QA ",JSON.stringify(report))
	get_tree().quit(0 if _errors.is_empty() else 1)


func _press(button: Button, label: String) -> void:
	_check(button.is_visible_in_tree(),"visible "+label)
	var bounds := button.get_global_rect()
	_check(button.has_meta("no_click_fx") and not button.has_meta("click_fx"),"clear caption "+label)
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = bounds.get_center()
		e.global_position = e.position
		e.pressed = down
		_view.push_input(e,true)
		if down:
			await _settle(3)
			_check(button.get_draw_mode()==BaseButton.DRAW_PRESSED and bounds==button.get_global_rect(),"held "+label)
			_check(float(button.get_meta("rim_phase",1.))<1.,"shine "+label)
			await _photo(label)


func _recycle() -> void:
	var original: Dictionary = GameDB.tower_parts.duplicate()
	preload("res://tools/verify/tower_shots.gd").add_fakes(400)
	_page.select_slot("weapon")
	await _settle(6)
	var grid := _page._grid
	grid.highlight_equipped()
	_check(grid._glint.part_id==Profile.hero_parts(_page.hero_id).weapon and grid._glint.is_processing(),"glint on equipped part")
	grid.scroll.scroll_vertical = 900
	grid.on_scrolled()
	await _settle(2)
	_check(not grid._glint.visible and not grid._glint.is_processing(),"no glint on recycled cell")
	grid.scroll.scroll_vertical = 0
	grid.on_scrolled()
	grid.highlight_equipped()
	_page.set_filter("epic",false)
	_check(grid._glint.part_id.is_empty(),"glint cleared on filter")
	GameDB.tower_parts = original


func _change(id: String, combo: bool) -> void:
	var slot := str(GameDB.tower_parts[id].slot)
	_page._tabs[slot].pressed.emit()
	await _settle(5)
	_page._grid.picked.emit(id)
	await _settle(15)
	_check(_page.picked_part()==id,"preview "+id)
	_cuts[id] = _frames
	await _record(36)
	await _press(_page._sheet.equip_button,id+"_down")
	_check(_page._assembly.is_busy() and not _page.is_sheet_open(),"begin "+id)
	await _record(60)
	_check(not _page._assembly.is_busy() and Profile.hero_parts(_page.hero_id)[slot]==id,"landed "+id)
	_check(_page._combo_fx.is_playing()==combo,"recipe "+id)
	for layer: String in TowerArt.LAYERS:
		var piece: TextureRect = _page._assembly._rects[layer]
		_check(piece.get_rect().is_equal_approx(_page._assembly._rect_for(layer)) and is_equal_approx(piece.modulate.a,1.) and piece.rotation==0.,"socket "+layer+" "+id)
	if combo:
		await _record(24)
		await _photo(id)
		await _record(108)
	else:
		await _record(18)
	_check(not _page._combo_fx.is_playing() and not _page._assembly._fx.visible,"settled "+id)


func _recipes() -> void:
	var fx := _page._combo_fx
	for language: String in ["ko","en","ja","zh"]:
		Profile.set_setting("language",language)
		for recipe: Dictionary in GameDB.part_sets:
			var caption := T.data("set",recipe.id,"name",recipe.name)
			fx.play(T.t("tower.combo_title"),caption,Vector2(170,145),recipe,recipe.id)
			fx.set_process(false)
			fx._process(0.53)
			_check(fx._line.width <= 354. and fx._heading.width <= 285.,language+recipe.id)
			_check(fx._ingredients.size()==2 and fx._ingredients[0]!=null and fx._ingredients[1]!=null, "pair "+recipe.id)
			_check(fx._has_point(fx._middle) and not fx._has_point(Vector2.ZERO),"banner bounds "+recipe.id)
			fx.stop()
			_check(not fx.is_processing() and fx._ingredients.is_empty() and fx._sparks.is_empty(),"release "+recipe.id)
	Profile.set_setting("language","ko")


func _record(count: int) -> void:
	for i: int in count:
		await RenderingServer.frame_post_draw
		if _page._assembly.is_busy() and _page._assembly._slot=="body":
			var layers := _page._assembly._rects
			var body: TextureRect = layers.body
			var front: TextureRect = layers.front
			_check(body.modulate==front.modulate and body.scale==front.scale and body.rotation==front.rotation,"body and front together")
		if i%_step==0:
			var file := _dir+"f%03d.jpg"%_frames
			if _view.get_texture().get_image().save_jpg(file,0.98)!=OK:
				_errors.append(file)
			_frames += 1


func _tiers() -> void:
	var sample := SubViewport.new()
	sample.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sample.size = Vector2i(1400,480)
	add_child(sample)
	sample.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE*2)
	var bg := ColorRect.new()
	bg.size = Vector2(700,240)
	bg.color = Color("0b1226")
	sample.add_child(bg)
	var tex := TowerArt.texture("weapon_crossbow",1)
	var at := Vector2(12.,10.)
	for rank: String in ["common","rare","epic","legend"]:
		var cell := Button.new()
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cell.position = at
		cell.size = Vector2(331,90)
		bg.add_child(cell)
		cell.flat = true
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var item := {"equipped":false,"locked":false,"combo":false,"delta":5.4,"rarity":rank,"role":"","name":TowerPage.part_name("weapon_crossbow")}
		cell.draw.connect(Forge.cell.bind(cell,item,tex,T.t("tower.badge.on"),true))
		at = Vector2(355.,at.y) if at.x<100. else Vector2(12.,at.y+110.)
	await _settle(4)
	await RenderingServer.frame_post_draw
	var png := sample.get_texture().get_image()
	_check(png.save_png(_dir+"tiers.png")==OK,"tiers")
	_check(png.get_pixel(3,3).v<0.28 and png.get_pixel(120,110).v>0.28,"grade sample rendered")
	sample.queue_free()


func _photo(label: String) -> void:
	await RenderingServer.frame_post_draw
	_check(_view.get_texture().get_image().save_png(_dir+label+".png")==OK,label)


func _check(success: bool, subject: String) -> void:
	_checks += 1
	if not success:
		_errors.append(subject)


func _settle(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame
