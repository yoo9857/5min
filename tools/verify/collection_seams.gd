## --fixed-fps 60 --script res://tools/verify/collection_seams.gd -- <캡처 경로>
## 배포판은 --main-pack <exe> 와 이 스크립트의 절대 경로를 쓴다. 탭 이동 중과 멈춘 뒤 모두 실제 출력 픽셀을 검사한다.
extends SceneTree

const SIZES := [Vector2i(450,800), Vector2i(451,800), Vector2i(452,800), Vector2i(460,812),
	Vector2i(480,854), Vector2i(540,960), Vector2i(600,1066), Vector2i(720,1280)]
var _folder: String
var _issues := 0
var _samples := 0
var _worst := 0.0


func _initialize() -> void:
	_folder = OS.get_cmdline_user_args()[0] + "/"
	DirAccess.make_dir_recursive_absolute(_folder)
	call_deferred("_run")


func _run() -> void:
	var lobby: Variant = load("res://scenes/lobby.tscn").instantiate()
	lobby.enter({})
	root.add_child(lobby)
	for dims: Vector2i in SIZES:
		root.size = dims
		for i: int in 5:
			await process_frame
		for tab: String in ["character", "weapon"]:
			lobby.select_tab(tab)
			var page: Variant = lobby._pages[tab]
			var hero := tab == "character"
			var item := "archivist" if hero else "seraph_wand"
			page.view(item)
			var holder: Control = page._art_button.get_parent() if hero else page.art_view.get_parent()
			for tick: int in 19:
				await RenderingServer.frame_post_draw
				if tick < 3 or page.modulate.a < 0.8:
					continue
				var key := "%s_%d_%02d" % [tab, dims.x, tick]
				var image := root.get_texture().get_image()
				var box := root.get_final_transform() * holder.get_global_rect()
				_check(image, box, key, tick == 18)
				if tick == 14:
					page.view("swordsman" if hero else "training_sword")
				elif tick == 16:
					page.view(item)
			print("TAB ",tab," ",root.size," ",page.viewing()," opacity ",page.modulate.a)
			if page.viewing() != item or root.size != dims:
				_issues += 1
	lobby.queue_free()
	await process_frame
	print("SAMPLES ",_samples," ISSUES ",_issues," WORST ",_worst)
	quit(1 if _issues > 0 or _samples < SIZES.size() * 2 else 0)


func _check(image: Image, box: Rect2, key: String, save: bool) -> void:
	var x := roundi(box.end.x)
	var top := ceili(box.position.y + box.size.y * 0.14)
	var end := floori(box.end.y - box.size.y * 0.14)
	if x < 6 or x+4 >= image.get_width() or top < 0 or end >= image.get_height() or end <= top:
		push_error("invalid capture %s %s %s" % [key,box,image.get_size()])
		_issues += 1
		return
	var worst := 0.0
	for col: int in range(x-2,x+2):
		var dark := 0
		for row: int in range(top,end,3):
			var left := image.get_pixel(col-1,row).get_luminance()
			var mid := image.get_pixel(col,row).get_luminance()
			var right := image.get_pixel(col+1,row).get_luminance()
			if minf(left,right)-mid > 0.07:
				dark += 1
		worst = maxf(worst, float(dark) / ceilf(float(end-top)/3.0))
	_worst = maxf(worst,_worst)
	_samples += 1
	if worst > 0.15:
		if _issues < 2 or save:
			print("LINE ",key," ",box," share=",worst)
		save = save or _issues < 2
		_issues += 1
	if save and image.save_png(_folder + key + ".png") != OK:
		_issues += 1
