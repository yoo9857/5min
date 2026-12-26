## 매일 할 일: 지금 받을 수 있는 것이 위로 온다. 누르면 바로 그 화면으로
extends "res://game/app/guide/book/guide_leaf.gd"

const Rules := preload("res://game/net/raid_rules.gd")

var rows: Array[Button] = []


## [그림, 이름, 설명, 가는 곳, 남은 일(글), 지금 할 수 있나]
static func chores() -> Array[Array]:
	var out: Array[Array] = []
	var fresh := Profile.attendance_ready()
	out.append(["res://art/ui/shortcuts/attendance.png", T.t("side.attendance"), T.t("guidebook.daily.attendance"), "attendance", T.t("guidebook.daily.get") if fresh else T.t("guidebook.daily.got"), fresh])
	for pool: String in ["character", "weapon", "part"]:
		var free := Gacha.free_ready(pool)
		out.append(["res://art/ui/icons/%s.png" % ("gacha" if pool == "character" else "weapon" if pool == "weapon" else "tower"), T.t("guidebook.daily.free_%s" % pool), T.t("guidebook.daily.free"), "pull:" + pool,
				T.t("guidebook.daily.get") if free else T.t("guidebook.daily.got"), free])
	var ids := GameDB.mission_ids()
	var done := ids.filter(func(id: String) -> bool: return Profile.daily_done(id)).size()
	out.append(["res://art/ui/shortcuts/daily.png", T.t("side.daily"), T.t("guidebook.daily.missions"), "daily", "%d / %d" % [done, ids.size()], done < ids.size() or Profile.daily_claimable()])
	if Kit.SideLink.boss_unlocked():
		var chances := Rules.clears_left(Profile.data.get("raid", {}), Rules.today(), GameDB.bal("boss", {}))
		out.append(["boss", T.t("guidebook.quest.raid"), T.t("guidebook.daily.raid"), "raid", T.t("radiance.left", [chances]), chances > 0])
	var mail := Profile.mail_unclaimed()
	if mail > 0:
		out.append(["res://art/ui/shortcuts/mail.png", T.t("side.mail"), T.t("guidebook.daily.mail"), "mail", T.t("guidebook.daily.count", [mail]), true])
	if not Profile.events_open().is_empty():
		var gifts := Profile.events_open().filter(func(id: String) -> bool: return Profile.event_claimable(id)).size()
		out.append(["res://art/ui/shortcuts/event.png", T.t("side.event"), T.t("guidebook.daily.events"), "events", T.t("guidebook.daily.count", [gifts]) if gifts > 0 else T.t("guidebook.daily.open"), gifts > 0])
	var first := out.filter(func(row: Array) -> bool: return row[5])
	var rest := out.filter(func(row: Array) -> bool: return not row[5])
	first.append_array(rest)
	out.assign(first)
	return out


func _build() -> void:
	add_child(Kit.text(T.t("guidebook.daily.rule"), 21))
	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	rows.clear()
	for chore: Array in chores():
		var where := str(chore[3])
		var tall := clampf((room.y - 70.0) / ceilf(chores().size() / 2.0) - 10.0, 74.0, 118.0) if wide else 88.0
		var b := Kit.way(Kit.emblem(str(chore[0])), str(chore[1]), str(chore[2]), func() -> void: left.emit(where), str(chore[4]), bool(chore[5]), 25, tall)
		if not bool(chore[5]):
			b.modulate = Color(1, 1, 1, 0.62)
		grid.add_child(b)
		rows.append(b)
