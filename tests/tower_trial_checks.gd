## 타워 책의 조립 사슬과 시험 전투 (tests/suites/landscape_pages.gd 가 부른다). 한 장면씩 넘기며 움직임을 잰다.
extends RefCounted

const Hoist := preload("res://game/ui/tower_hoist.gd")
const Trial := preload("res://game/ui/tower_trial.gd")
const Bond := preload("res://game/app/pages/tower_bond.gd")
const Tally := preload("res://game/ui/tower_tally.gd")
const STEP := 1.0 / 60.0


static func _stand(root: Node) -> Hoist:
	var hoist := Hoist.new()
	hoist.size = Vector2(300, 520)
	root.add_child(hoist)
	hoist.set_process(false)
	hoist.pulley = Vector2(150, -10)
	hoist.show_parts({ "base": "base_oak", "body": "body_fire", "weapon": "weapon_crossbow", "rune": "rune_chain" })
	return hoist


static func _with(hoist: Hoist, changes: Dictionary) -> Dictionary:
	var parts := hoist._equipped.duplicate()
	parts.merge(changes, true)
	return parts


## 몸체를 갈아 끼울 때 그 위의 무기 · 붙어 있는 룬 · 갈고리가 몸체와 한 덩어리로 움직이나
static func chain(check: Callable, root: Node) -> void:
	for change: Dictionary in [{ "body": "body_storm" }, { "base": "base_stone" }, { "body": "body_lion", "weapon": "weapon_roar" }]:
		var hoist := _stand(root)
		var slots: Array[String] = []
		slots.assign(change.keys())
		hoist.hang(_with(hoist, change), slots)
		var torn := 0.0
		var swung := 0.0
		var slipped := 0.0
		var jumped := 0.0
		var last := hoist._offset.duplicate()
		for frame: int in 150:
			if frame == 90:
				hoist.show_parts(hoist._equipped)
			hoist._process(STEP)
			if hoist.hanging.is_empty():
				break
			torn = maxf(torn, ((hoist._offset["rune"] as Vector2) - (hoist._offset["body"] as Vector2)).length() if frame > 45 else 0.0)
			var body: TextureRect = hoist._rects["body"]
			for layer: String in ["weapon", "rune", "front"]:
				swung = maxf(swung, absf((hoist._rects[layer] as TextureRect).rotation - body.rotation))
			if hoist._grip >= 1.0 and hoist._held() and hoist._lowering < hoist.LOWER_SEC:
				slipped = maxf(slipped, absf((hoist._home["weapon"] as Rect2).position.y + (hoist._offset["weapon"] as Vector2).y - hoist.REACH - hoist._hook.y))
			for slot: String in ["weapon", "rune"]:
				jumped = maxf(jumped, ((hoist._offset[slot] as Vector2) - (last[slot] as Vector2)).length() if frame > 0 and not slots.has(slot) else 0.0)
			last = hoist._offset.duplicate()
		var name_ := ", ".join(slots)
		check.call(torn < 0.6, "조립 사슬 (%s): 룬은 몸체에 붙어 간다 (%.2fpx)" % [name_, torn])
		check.call(swung < 0.0005, "조립 사슬 (%s): 무기 · 룬이 몸체와 같은 각도로 흔들린다 (%.4f)" % [name_, swung])
		check.call(slipped < 0.6, "조립 사슬 (%s): 갈고리와 짐 사이의 밧줄 길이가 그대로다 (%.2fpx)" % [name_, slipped])
		check.call(jumped < 16.0, "조립 사슬 (%s): 갈아 끼우지 않는 부품은 튀지 않는다 (%.1fpx)" % [name_, jumped])
		check.call(hoist.hanging.is_empty() and hoist._offset.values().all(func(at: Vector2) -> bool: return at == Vector2.ZERO), "조립 사슬 (%s): 끝나면 모두 제자리다" % name_)
		hoist.free()


## 다른 탑으로 바꾸면 네 부품이 모두 새로 내려와 쌓이고, 짓는 도중에 다른 것을 누르면 바로 다 지어진다
static func raising(check: Callable, root: Node) -> void:
	var hoist := _stand(root)
	var other := { "base": "base_stone", "body": "body_storm", "weapon": "weapon_cannon", "rune": "rune_chain" }
	var finished := [0]
	hoist.built.connect(func() -> void: finished[0] += 1)
	hoist.afresh = true
	hoist.show_parts(other, true)
	check.call(hoist._raising >= 0.0 and not hoist.is_busy() and hoist.hanging.size() == TowerArt.SLOTS.size(), "탑 짓기: 네 부품이 함께 매달리고, 짓는 동안에도 다음 손길을 막지 않는다")
	var spent := 0.0
	while hoist._raising >= 0.0 and spent < 6.0:
		hoist._process(STEP)
		spent += STEP
	check.call(finished[0] == 1 and spent < 2.6 and hoist._equipped == other and hoist.fitted(), "탑 짓기: %.1f초 안에 다 쌓이고 한 번만 알린다 (%d번)" % [spent, finished[0]])
	check.call(hoist._offset.values().all(func(at: Vector2) -> bool: return at.length() < 0.6), "탑 짓기: 끝나면 모두 제자리다")
	hoist.afresh = true
	hoist.show_parts({ "base": "base_oak", "body": "body_fire", "weapon": "weapon_crossbow", "rune": "rune_chain" }, true)
	for i: int in 12:
		hoist._process(STEP)
	hoist.swap("weapon", "weapon_cannon")
	check.call(hoist._raising < 0.0 and hoist._equipped["weapon"] == "weapon_cannon" and hoist._equipped["body"] == "body_fire", "탑 짓기: 짓는 도중에 무기를 바꾸면 나머지는 바로 다 지어진다")
	hoist.free()


## 조합의 그림: 매달린 동안은 잉크 선, 맞물리면 물감이 찍히고 옅게 남는다. 다른 것을 고르면 멈춘다
static func bond(check: Callable, root: Node) -> void:
	var hoist := _stand(root)
	var page := Bond.new()
	page.size = Vector2(700, 800)
	root.add_child(page)
	page.set_process(false)
	page.setup(hoist)
	page.lay(Vector2(350, 400), 200.0, 700.0, 80.0)
	var flows: Array[PackedVector2Array] = []
	var ids: Array = Bond.Effects.SETS.keys()
	page.follow(ids[0], true)
	_roll_on(page, flows, 0.8)
	check.call(page.recipe == ids[0] and page._dye == 0.0 and page._outline > 0.5 and not page.playing(), "조합 그림: 매달아 본 조합은 잉크 선으로만 비친다")
	var flat := []
	for id: String in ids:
		page.cue(id)
		var waited := page.written()
		_roll_on(page, flows, Bond.STRIKE_AT - 0.03)
		var early := page._dye
		_roll_on(page, flows, Bond.LENGTH + 1.2)
		if waited != 0.0 or early > 0.0 or page.playing() or page._dye < 1.0 or absf(page._load - Bond.QUIET) > 0.02 or not page._marks.is_empty():
			flat.append(id)
	check.call(ids.size() == GameDB.part_sets.size() and flat.is_empty(), "조합 그림: 조합 %d개 모두 맞물린 뒤에 찍히고, 끝나면 옅게 남는다 %s" % [ids.size(), str(flat)])
	page.cue(ids[1])
	_roll_on(page, flows, Bond.FADE_SEC + Bond.STRIKE_AT + 0.2)
	var busy := page.playing()
	page.follow("", false)
	check.call(busy and not page.playing(), "조합 그림: 도중에 다른 부품을 고르면 연출이 멈춘다")
	_roll_on(page, flows, 0.6)
	check.call(page.recipe == "", "조합 그림: 조합이 풀리면 찍힌 그림도 사라진다")
	page.follow("no_such_set", true)
	_roll_on(page, flows, 0.4)
	check.call(page.recipe == "", "조합 그림: 모르는 조합은 비치지 않는다")
	page.free()
	hoist.free()


static func _roll_on(page: Bond, flows: Array[PackedVector2Array], sec: float) -> void:
	var left := sec
	while left > 0.0:
		page.advance(STEP, flows)
		left -= STEP


## 부품을 빠르게 연달아 넘겨도 들어오는 거리가 쌓여 멀리 밀려나지 않나
static func flicking(check: Callable, root: Node) -> void:
	var hoist := _stand(root)
	var far := 0.0
	for slot: String in TowerArt.SLOTS:
		var slots: Array[String] = [slot]
		for id: String in GameDB.tower_parts:
			if str((GameDB.tower_parts[id] as Dictionary)["slot"]) != slot or id == hoist.part(slot):
				continue
			hoist.hang(_with(hoist, { slot: id }), slots)
			hoist._process(STEP)
			var goal: Vector2 = hoist._apart_goal[slot] + (hoist._apart_goal["body"] if slot == "weapon" or slot == "rune" else Vector2.ZERO)
			far = maxf(far, ((hoist._offset[slot] as Vector2) - goal).length() - goal.length())
	check.call(far <= hoist.ENTER + 1.0, "조립 사슬: 빠르게 넘겨 봐도 부품이 멀리 밀려나지 않는다 (%.0fpx)" % far)
	hoist.free()


## 내려올 때 몸체와 무기의 사이가 벌어졌다 좁아지지 않나 (몸체가 앉은 다음에만 좁아진다)
static func lowering(check: Callable, root: Node) -> void:
	var hoist := _stand(root)
	var slots: Array[String] = ["body"]
	hoist.hang(_with(hoist, { "body": "body_storm" }), slots)
	for frame: int in 90:
		hoist._process(STEP)
	hoist.show_parts(hoist._equipped)
	var widest := 0.0
	var narrowest := 999.0
	while hoist._lowering < hoist.LOWER_SEC and hoist.is_busy():
		var gap := (hoist._offset["body"] as Vector2).y - (hoist._offset["weapon"] as Vector2).y
		widest = maxf(widest, gap)
		narrowest = minf(narrowest, gap)
		hoist._process(STEP)
	check.call(widest - narrowest < 0.6, "조립 사슬: 내려오는 동안 몸체와 무기의 사이가 그대로다 (%.1f~%.1fpx)" % [narrowest, widest])
	hoist.free()


## 시험 전투는 전투와 같은 값으로 쏜다: 한 번에 맞는 수 · 간격 · 둔화. 정한 시간 동안 무리가 이어지고 센 탑이 더 많이 쓰러뜨린다
static func battle(check: Callable, root: Node) -> void:
	var hoist := _stand(root)
	var trial := Trial.new()
	trial.size = Vector2(660, 760)
	root.add_child(trial)
	trial.set_process(false)
	trial.setup(hoist)
	trial.lay(Vector2(40, 640), 330.0, 700.0, 109.0, trial.cell())
	for i: int in 400:
		if trial.ready_to_march():
			break
		OS.delay_msec(5)
		await root.get_tree().process_frame
	check.call(trial.ready_to_march() and trial._wave().size() >= 4, "시험 전투: 몬스터 그림을 모두 뒤에서 읽었다")
	var weak := _fight(trial, hoist, "weapon_crossbow", { "damage": 20.0, "interval": 0.4, "range": 5.5, "extra_targets": 0 })
	check.call(weak["count"] > 0 and weak["told"] == [weak["count"]] and weak["left"] == 0, "시험 전투: 시간이 다 되면 쓰러뜨린 수를 한 번 알리고 남은 몬스터가 물러난다 %s" % weak)
	check.call(absf(float(weak["gap"]) - 0.4) < 0.03, "시험 전투: 공격 간격이 능력치와 같다 (%.2f초)" % weak["gap"])
	check.call(int(weak["most"]) == 1, "시험 전투: 연쇄가 없으면 한 번에 하나만 쏜다")
	var chained := _fight(trial, hoist, "weapon_crossbow", { "damage": 20.0, "interval": 0.4, "range": 5.5, "extra_targets": 1 })
	check.call(int(chained["most"]) == 2, "시험 전투: 연쇄 +1 이면 한 번에 둘을 쏜다 (%d)" % chained["most"])
	var strong := _fight(trial, hoist, "weapon_crossbow", { "damage": 60.0, "interval": 0.4, "range": 5.5, "extra_targets": 1 })
	check.call(int(strong["count"]) >= int(weak["count"]) + 3, "시험 전투: 센 탑이 같은 시간에 더 많이 쓰러뜨린다 (%d > %d마리)" % [strong["count"], weak["count"]])
	var mighty := _fight(trial, hoist, "weapon_crossbow", { "damage": 400.0, "interval": 0.2, "range": 5.5, "extra_targets": 2 })
	check.call(int(mighty["count"]) > int(strong["count"]) and int(mighty["crowd"]) <= 14, "시험 전투: 아주 센 탑에도 무리가 끊이지 않고(%d마리), 종이에 한꺼번에 몰리지 않는다 (%d)" % [mighty["count"], mighty["crowd"]])
	var idle := _fight(trial, hoist, "weapon_crossbow", { "damage": 0.01, "interval": 0.4, "range": 5.5 })
	check.call(idle["told"] == [0] and float(idle["sec"]) < 12.0 and trial._foes.is_empty() and int(idle["crowd"]) <= 24, "시험 전투: 하나도 못 쓰러뜨려도 시간이 되면 멈추고 몬스터가 지워진다 (%d)" % idle["crowd"])
	var free_walk := _walked(trial, 0.0)
	var slowed := _walked(trial, 0.5)
	check.call(absf(slowed / free_walk - 0.5) < 0.05, "시험 전투: 둔화 50%%면 걸음이 절반이다 (%.2f)" % (slowed / free_walk))
	trial.begin("weapon_crossbow", { "damage": 20.0, "interval": 0.4, "splash": 99.0, "splash_ratio": 0.5, "crit_chance": 0.0 }, "fire", "fire")
	var near := trial._foes[0]
	var beside := trial._foes[1]
	for foe: Dictionary in [near, beside]:
		foe["seen"] = 1.0
		foe["hp"] = 1000.0
	trial._strike(near, 20.0, false, {}, 2.0)
	check.call(is_equal_approx(float(near["hp"]), 960.0) and is_equal_approx(float(beside["hp"]), 990.0), "시험 전투: 광선이 달아오른 몫은 직격에만 붙고 번지는 피해는 그대로다 (전투와 같다: %s · %s)" % [near["hp"], beside["hp"]])
	trial.halt()
	check.call(not trial.running() and hoist.aim == -1, "시험 전투: 멈추면 무기가 다시 천천히 돈다")
	trial.free()
	hoist.free()


static func _fight(trial: Trial, hoist: Hoist, weapon: String, stats: Dictionary) -> Dictionary:
	var told: Array[int] = []
	var note := func(count: int) -> void: told.append(count)
	trial.finished.connect(note)
	trial.begin(weapon, stats, "fire", "fire")
	var clock := 0.0
	var shots: Array[float] = []
	var most := 0
	var crowd := 0
	while (trial.running() or not trial._foes.is_empty()) and clock < 14.0:
		clock += STEP
		hoist._process(STEP)
		trial._process(STEP)
		crowd = maxi(crowd, trial._foes.filter(func(foe: Dictionary) -> bool: return foe["out"]).size())
		var fresh := 0
		for shot: Dictionary in trial._flying:
			if float(shot["age"]) <= STEP / Trial.FLIGHT_SEC + 0.001:
				fresh += 1
		if fresh > 0:
			shots.append(clock)
			most = maxi(most, fresh)
	trial.finished.disconnect(note)
	var gap := 99.0
	for i: int in range(1, shots.size()):
		gap = minf(gap, shots[i] - shots[i - 1])
	return { "told": told, "count": trial.fallen, "crowd": crowd, "left": trial._foes.size(), "sec": clock, "gap": gap, "most": most }


## 첫 몬스터가 0.4초 동안 걸은 거리
static func _walked(trial: Trial, slow: float) -> float:
	trial.begin("weapon_crossbow", { "damage": 0.0, "interval": 99.0, "range": 0.0, "slow_ratio": slow }, "fire", "fire")
	for i: int in 30:
		trial._process(STEP)
	var foe := trial._foes[0]
	var from := float(foe["at"])
	for i: int in 24:
		trial._process(STEP)
	var far := absf(float(foe["at"]) - from)
	trial.halt()
	return maxf(far, 0.001)


## 막대 세기: 두 줄에 다 들어가고, 다음 조립의 수를 앞 조립과 견준다
static func tally(check: Callable, root: Node) -> void:
	var sheet := Tally.new()
	sheet.size = Vector2(170, 112)
	root.add_child(sheet)
	sheet.start(Color.RED)
	for i: int in 14:
		sheet.add()
	sheet.close(14)
	var first := sheet._gain
	sheet.start(Color.RED)
	sheet.close(17)
	check.call(first == 0 and sheet._gain == 3, "시험 전투의 셈: 첫 조립은 수만, 다음 조립부터는 앞과의 차이를 적는다 (%d, %d)" % [first, sheet._gain])
	var spill := PackedInt32Array()
	for count: int in [5, 30, 45, 60]:
		var shrink := sheet._fit(count)
		var rows := ceilf(ceilf(count / 5.0) / floorf(sheet.size.x / (Tally.BUNDLE * shrink)))
		if rows * Tally.ROW * shrink > Tally.ROW * Tally.ROWS + 1.0:
			spill.append(count)
	check.call(spill.is_empty(), "시험 전투의 셈: 60마리까지 두 줄 자리에 들어간다 %s" % str(spill))
	sheet.wipe()
	check.call(sheet._marks.is_empty() and sheet._sum < 0, "시험 전투의 셈: 새 부품을 매달면 지워진다")
	sheet.free()


## 무기마다 적힌 포구의 자리가 그 그림 위에 있나 (왼쪽 앞을 보는 그림)
static func muzzles(check: Callable) -> void:
	var forms: Dictionary = (JsonIO.read(Trial.FX_PATH)["data"] as Dictionary)["weapons"]
	var off := PackedStringArray()
	for id: String in TowerArt.meta():
		if not id.begins_with("weapon_"):
			continue
		var tip: Array = (forms.get(id, {}) as Dictionary).get("tip", [])
		if tip.size() != 2:
			off.append(id + " 없음")
			continue
		var art := TowerArt.texture(id, TowerArt.DIR_FRAMES[Trial.LEFT][0]).get_image()
		if art.is_compressed():
			art.decompress()
		var at := Vector2i(Vector2(art.get_size()) * Vector2(1.0 - float(tip[0]), float(tip[1])))
		if art.get_pixelv(at.clamp(Vector2i.ZERO, art.get_size() - Vector2i.ONE)).a < 0.5:
			off.append("%s %s" % [id, tip])
	check.call(off.is_empty(), "시험 전투: 무기마다 포구가 그림 위에 있다 %s" % off)
