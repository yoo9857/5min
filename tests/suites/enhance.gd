## 강화 의식: 무기의 의식 · 용사의 마법진과 연기 (enhance_rite · enhance_ascent · enhance_circle)
extends "res://tests/suite.gd"

const Ascent := preload("res://game/app/pages/enhance_ascent.gd")
const Serpent := preload("res://game/app/pages/enhance_serpent.gd")
const Sigil := preload("res://game/app/pages/enhance_sigil.gd")
const Circle := preload("res://game/app/pages/enhance_circle.gd")


func test_enhance_rite() -> void:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	add_child(lobby)
	await get_tree().process_frame
	var hero := Profile.selected_class()
	var arm := Profile.worn_weapon(hero)
	var opened := func() -> Array[Node]: return lobby.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.has_method("burst_time") and not n.is_queued_for_deletion())
	Profile._add_currency("coins", 9000000)
	var lengths: Array[float] = []
	for level: int in [1, 6, 11]:
		for tab: String in ["weapon", "character"]:
			var id := arm if tab == "weapon" else hero
			Profile.set_enhance_level(tab, id, level - 1)
			for i: int in 6:
				Profile.gain(tab, id)
			Profile._add_currency("claws", 5)
			lobby.select_tab(tab, false)
			var page: Control = lobby._character_page
			if tab == "weapon":
				page = lobby._weapon_page
			page.call("view", id)
			await get_tree().process_frame
			(page.get("loadout") as LoadoutBox).enhance_button.pressed.emit()
			await get_tree().process_frame
			var rites: Array[Node] = opened.call()
			check(rites.size() == 1 and Enhance.level(tab, id) == level, "강화 의식: +%d 에서 하나만 열리고 단계는 이미 올라 있다 (%s)" % [level, tab])
			if rites.is_empty():
				continue
			var band: Control = page.get("_enhance_fx")
			check(not band.visible and (tab != "weapon" or not lobby._weapon_page.art_view._front.visible), "강화 의식: 도는 동안 전시대는 비고 결과 띠는 아직 없다 (%s)" % tab)
			if tab == "weapon":
				lengths.append(float(rites[0].call("length")))
			rites[0].call("skip")
			await get_tree().process_frame
			check((rites[0].get("_number") as Control).visible, "강화 의식: 누르면 터지는 순간으로 건너뛴다 (%s)" % tab)
			rites[0].call("skip")
			await pass_time(0.45 if tab == "weapon" else 1.0)
			check((opened.call() as Array[Node]).is_empty() and band.visible and (tab != "weapon" or lobby._weapon_page.art_view._front.visible), "강화 의식: 한 번 더 누르면 끝나고 무기와 결과 띠가 돌아온다 (%s)" % tab)
	check(lengths.size() == 3 and lengths[0] < lengths[1] and lengths[1] < lengths[2] and lengths[2] < 3.6, "강화 의식: 단계가 높을수록 길되 3.6초 안 %s" % str(lengths))
	lobby._weapon_page.loadout.enhance_button.pressed.emit()
	lobby.queue_free()
	await get_tree().process_frame
	check(not is_instance_valid(lobby), "강화 의식: 도는 중에 로비를 나가도 남지 않는다")


func test_enhance_stroke() -> void:
	var before := 0.0
	var steady := true
	for i: int in 101:
		var now := Circle.stroke(1.0 + i * 0.01, 1.0, 2.0, true)
		steady = steady and now >= before - 0.0001 and now <= 1.0
		before = now
	check(steady and is_equal_approx(before, 1.0) and is_zero_approx(Circle.stroke(0.9, 1.0, 2.0, true)), "마법진: 획은 뒤로 가지 않고 박동에 꼭 닫힌다 (%.3f)" % before)
	check(Circle.stroke(1.96, 1.0, 2.0, true) < 0.98 and Circle.stroke(1.5, 1.0, 2.0, true) > 0.6, "마법진: 빠르게 돌다가 닫히기 직전에 머뭇거린다")
	var sheet := Circle.RUNES.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var whole := 0
	for i: int in 12:
		var cell := sheet.get_region(Rect2i(i % 4 * 128, floori(i / 4.0) * 128, 128, 128))
		var used := cell.get_used_rect()
		var edge := 0.0
		for at: int in 128:
			edge = maxf(edge, maxf(maxf(cell.get_pixel(at, 0).a, cell.get_pixel(at, 127).a), maxf(cell.get_pixel(0, at).a, cell.get_pixel(127, at).a)))
		whole += int(used.size.y > 50 and edge < 0.1)
	check(whole == 12, "마법진: 룬 글자 열두 개가 잘리지 않고 칸 안에 들어 있다 (%d)" % whole)


func test_enhance_ascent() -> void:
	for tier: int in 3:
		var act := Ascent.new()
		add_child(act.behind)
		add_child(act.front)
		var beats: Array[float] = [1.0, 1.7]
		var burst := 2.2
		act.begin(tier, Vector2(360, 900), 300.0, 720.0, 0.2, beats, burst, 4.0)
		var top := 0.0
		var low := 0.0
		var widest := 0.0
		var covered := 0.0
		var most := 0
		for i: int in 80:
			var age := i * 0.05
			act.paint(age)
			top = maxf(top, act.height())
			low = minf(low, act.height())
			if age > 1.05 and age < 1.6:
				var face := act._at(Vector2(0.0, 0.70)) - Vector2(0.0, act.height())
				for strip: Array in act._smoke.front.strips:
					var ends: PackedVector2Array = strip[1]
					if ((ends[0] + ends[3]) * 0.5).distance_to(face) < 0.30 * 300.0:
						covered = maxf(covered, (strip[2] as PackedColorArray)[0].a)
			most = maxi(most, act._smoke.front.strips.size() + act._smoke.behind.strips.size())
			widest = maxf(widest, act.zoom())
		act.paint(burst)
		var bent := 0.0
		var mixed := 0
		var clear := 0.0
		for i: int in 200:
			act.paint(1.8 + i * 0.011)
			bent = maxf(bent, maxf(absf(act.squash().x - 1.0), absf(act.squash().y - 1.0)))
			if act.door().z > 1.0:
				mixed += int(act.melt() < 1.0 or act._leave() > 0.0)
				clear = maxf(clear, act.door().z)
		var hub := Vector2(act.door().x, act.door().y)
		check(bent < 0.06, "강화의 액션: %d단계 — 용사를 늘이거나 누르지 않는다 (%.3f)" % [tier, bent])
		check(mixed == 0 and clear > 0.94 * maxf(hub.distance_to(Vector2.ZERO), hub.distance_to(Vector2(720, 0))), "강화의 액션: %d단계 — 용사와 연기가 다 풀린 뒤에야 문이 열리고, 문은 화면 밖까지 열린다 (%.0f px)" % [tier, clear])
		act.paint(burst)
		check(top > 60.0 and low >= -8.0 and is_zero_approx(act.height()), "강화의 액션: %d단계 — 솟았다가 착지하면 땅을 딛는다 (%.0f px)" % [tier, top])
		check(most > 20 and most < 260 and is_zero_approx(covered), "강화의 액션: %d단계 — 연기가 감아 오르되 얼굴은 덮지 않는다 (가장 많을 때 %d 뭉치)" % [tier, most])
		check(widest < 1.25, "강화의 액션: %d단계 — 화면이 너무 다가가지 않는다 (%.2f)" % [tier, widest])
		act.behind.free()
		act.front.free()


## 연기의 용: 바닥 밑에서 솟는 자리가 이어지고, 세로 폰에서도 넓은 화면에서도 머리가 화면 안에 있다
func test_enhance_serpent() -> void:
	for room: Vector2 in [Vector2(720, 1280), Vector2(1706, 1280), Vector2(2354, 1280), Vector2(2987, 1280)]:
		var dragon := Serpent.new()
		add_child(dragon.under)
		add_child(dragon.behind)
		add_child(dragon.front)
		dragon.dress(Color.WHITE, Vector2(room.x * 0.5, 900), 300.0, room.x)
		var jump := 0.0
		var last := dragon.spot(-1.2)
		for i: int in 200:
			var now := dragon.spot(-1.2 + i * 0.02)
			jump = maxf(jump, Vector2(now.x, now.y).distance_to(Vector2(last.x, last.y)))
			last = now
		check(jump < 0.06 * 300.0, "연기의 용: 길이 끊기지 않는다 (%d 폭, 가장 큰 걸음 %.1f px)" % [room.x, jump])
		var out := 0.0
		var back := 0
		var before := -INF
		for i: int in 60:
			var since := i * 0.03
			var head := Serpent.reach(since, -1.0)
			back += int(head < before - 0.0001)
			before = head
			dragon.paint(since, since + 2.0, 1.0, 0.0, -1.0)
			out = maxf(out, maxf(-dragon.skull.x, dragon.skull.x - room.x))
			out = maxf(out, -dragon.skull.y)
		check(back == 0 and out <= 0.0, "연기의 용: 뒷걸음치지 않고 머리가 화면 안에 있다 (%d 폭, 벗어남 %.0f px)" % [room.x, out])
		dragon.under.free()
		dragon.behind.free()
		dragon.front.free()


## 의식의 자세: 표에 적힌 컷이 그 용사의 공격 동작에 있고, 놓으면 다시 대기한다
func test_enhance_pose() -> void:
	var hero := HeroPreview.new()
	hero.size = Vector2(300, 300)
	add_child(hero)
	var poses: Dictionary = GameDB.bal("rite_pose", {})
	for cls: String in GameDB.classes:
		hero.show_hero(cls, "")
		await get_tree().process_frame
		var count := hero._body.sprite_frames.get_frame_count(&"attack_down")
		for name_of: String in ["rise", "land"]:
			var frames: Dictionary = poses[name_of]
			var want := int(frames.get(cls, frames["default"]))
			hero.hold(want)
			check(want < count and hero._body.frame == want and not hero._body.is_playing(), "의식의 자세: %s · %s = %d / %d 컷" % [cls, name_of, want, count])
		hero.hold(-1)
		check(hero._body.is_playing() and hero._body.animation != &"attack_down", "의식의 자세: %s 가 다시 대기한다" % cls)
	hero.queue_free()


func test_enhance_sigil() -> void:
	var known := true
	for level: int in range(1, 21):
		known = known and Sigil.knows(T.t("enhance.level", [level]))
	check(known and not Sigil.knows("+Lv.8"), "강화 숫자: 표의 글을 룬 글자로 모두 쓸 수 있다")
	var sheet := Sigil.SHEET.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var whole := 0
	for i: int in Sigil.SIGNS.length():
		var tall := Vector2i(300, -1)
		var thick := 0
		for y: int in range(0, 264, 2):
			var on := false
			for x: int in range(0, 192, 2):
				on = on or sheet.get_pixel(i % 6 * 192 + x, floori(i / 6.0) * 264 + y).r > 0.5
			if on:
				tall = Vector2i(mini(tall.x, y), maxi(tall.y, y))
				thick += 1
		whole += int(tall.x > 20 and tall.y < 244 and thick * 2 > (80 if i == 0 else 160))
	check(whole == Sigil.SIGNS.length(), "강화 숫자: 글자가 칸 안에 온전히 새겨져 있다 (%d)" % whole)


## 연기 뭉치가 구슬처럼 끊기지 않는다: 이웃한 뭉치가 늘 절반 넘게 겹친다
func test_smoke_trail() -> void:
	var smoke := preload("res://game/app/radiance_smoke.gd").new()
	var run := func(at: float) -> Vector3: return Vector3(900.0 * at * at, 300.0 * sin(at * 5.0), -1.0)
	smoke.begin()
	smoke.trail(run, 0.9, 0.0, 0.8, 200.0, 0.5)
	var far := 0.0
	var last := Vector2.INF
	for strip: Array in smoke.behind.strips:
		var ends: PackedVector2Array = strip[1]
		var here := (ends[0] + ends[3]) * 0.5
		if last != Vector2.INF:
			far = maxf(far, here.distance_to(last) / ends[0].distance_to(ends[2]))
		last = here
	check(smoke.behind.strips.size() > 20 and far < 0.5, "연기: 빨리 달려도 뭉치가 이어진다 (가장 먼 이웃 %.2f)" % far)
	smoke.behind.free()
	smoke.front.free()
