## 보상 화면 공용 부품: 출석 · 일일 미션 · 이벤트가 같은 모양을 쓴다 (한 곳을 고치면 셋이 같이 바뀐다).
##   reward_line  — 코인 · 보석 · 뽑기권 그림 + 수 (+ 미션 점수)
##   mission_row  — 미션 한 줄: 그림 · 이름 · 진행 막대 · 보상 · 단추 [받기] / [이동] / [완료] / (곧 시작)
##   day_grid · style_day_cell — 오늘만 직접 받을 수 있는 날짜 칸
class_name RewardUi
extends RefCounted

const ICON := 28.0
const SideSkin := preload("res://game/ui/side_skin.gd")
const Row := preload("res://game/ui/mission_row.gd")
const Day := preload("res://game/ui/reward_day.gd")
const DAY_UNITS := 4
const GAP := 10
const GEM := Color(0.95, 0.5, 1.0)
const POINTS := Color(1.0, 0.78, 0.3)
## 금테 칸(받을 줄) 위의 그림 색 (금색 위 금색은 안 보인다)
const ON_GOLD := Color(0.32, 0.18, 0.04)
## 잿불룡 재료: [보상의 열쇠, 그림 · 글자 이름]
const DRAGON: Array[Array] = [["claws", "claw"], ["scales", "scale"]]
## 뽑기권 그림: 뽑기 종류 → 아이콘 (하단 탭 그림과 같다)
const TICKET_ICONS := { "character": "character", "weapon": "weapon", "part": "tower" }


## 보상 묶음(표의 한 줄 또는 서버 응답)의 [그림 종류, 색, 수 글자, 선택 사항인 티켓 설명] 들
static func parts(reward: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	if int(reward.get("coins", 0)) > 0:
		out.append(["coin", UiTheme.GOLD, ShopPage.grouped(int(reward["coins"]))])
	if int(reward.get("gems", 0)) > 0:
		out.append(["gem", GEM, ShopPage.grouped(int(reward["gems"]))])
	for pair: Array in DRAGON:
		if int(reward.get(pair[0], 0)) > 0:
			out.append([pair[1], UiTheme.ACCENT, ShopPage.grouped(int(reward[pair[0]]))])
	var tickets := _tickets(reward)
	for pool: Variant in tickets:
		out.append([str(TICKET_ICONS.get(str(pool), "gacha")), UiTheme.GOLD, "x%d" % int(tickets[pool]), _ticket(str(pool), int(tickets[pool]))])
	for pair: Array in _items(reward):
		out.append([str(TICKET_ICONS.get(str(pair[0]), HeroWings.POOL if str(pair[0]) == HeroWings.POOL else "gacha")), UiTheme.ACCENT, Gacha.item_name(str(pair[0]), str(pair[1]))])
	return out


static func reward_line(reward: Dictionary, points: int = 0, centered: bool = false) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER if centered else BoxContainer.ALIGNMENT_BEGIN
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.accessibility_name = text(reward)
	for part: Array in parts(reward):
		var icon := SideSkin.icon(str(part[0]), ICON)
		line.add_child(icon)
		var amount := UiTheme.label(str(part[2]), UiTheme.SMALL_SIZE + 1, Color.WHITE)
		amount.add_theme_constant_override("outline_size", 3)
		line.add_child(amount)
	if points > 0:
		var tag := UiTheme.label(T.t("daily.points_reward", [points]), UiTheme.SMALL_SIZE - 2, POINTS)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(tag)
	return line


## 받은 보상 한 줄
static func text(reward: Dictionary) -> String:
	var out: Array[String] = []
	if int(reward.get("coins", 0)) > 0:
		out.append(T.t("shop.coins", [ShopPage.grouped(int(reward["coins"]))]))
	if int(reward.get("gems", 0)) > 0:
		out.append(T.t("shop.gems", [ShopPage.grouped(int(reward["gems"]))]))
	out.append_array(dragon_words(reward))
	var tickets := _tickets(reward)
	for pool: Variant in tickets:
		out.append(_ticket(str(pool), int(tickets[pool])))
	for pair: Array in _items(reward):
		out.append(Gacha.item_name(str(pair[0]), str(pair[1])))
	return " · ".join(out)


## 용의 발톱 · 비늘: "용의 발톱 3" (없으면 빈 목록)
static func dragon_words(reward: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for pair: Array in DRAGON:
		if int(reward.get(pair[0], 0)) > 0:
			out.append("%s %s" % [T.t("item." + str(pair[1])), ShopPage.grouped(int(reward[pair[0]]))])
	return out


static func _ticket(pool: String, count: int) -> String:
	return T.t("reward.ticket." + pool, [count]) if TICKET_ICONS.has(pool) else T.t("gacha.pull.ticket", [count])


static func mission_title(id: String, goal: int) -> String:
	if goal == 1 and id in ["attend", "win"]:
		return T.t("mission.%s.once" % id)
	return T.t("mission.%s.name" % id, [goal])


## 미션 한 줄. state: ready(받기) · doing(이동) · claimed(완료) · later(곧 시작 — 단추 잠김).
## 단추는 row.get_meta("button") — 누르면 ready 는 on_claim, doing 은 on_go
static func mission_row(title: String, action: String, have: int, goal: int, reward: Dictionary, points: int, state: String,
		on_claim: Callable, on_go: Callable) -> PanelContainer:
	return Row.create(title, action, have, goal, reward, points, state, on_claim, on_go)


## 줄이 몇 개뿐일 때 (mission_row.gd)
static func enlarge(row: Control) -> void:
	Row.enlarge(row)


## 날짜 칸들: 4칸씩 줄, 큰 보상(big)은 두 칸 너비. 만든 칸은 cells 에 차례로
static func day_grid(rewards: Array, cells: Array[Control], on_claim := Callable()) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", GAP)
	var row: HBoxContainer = null
	var units := DAY_UNITS
	for i: int in rewards.size():
		var reward: Dictionary = rewards[i]
		var width := 2 if bool(reward.get("big", false)) else 1
		if row == null or units + width > DAY_UNITS:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", GAP)
			rows.add_child(row)
			units = 0
		units += width
		var cell := Day.new()
		cell.setup(i, reward, on_claim)
		cell.size_flags_stretch_ratio = float(width)
		row.add_child(cell)
		cells.append(cell)
	return rows


static func style_day_cell(cell: Control, state: String) -> void:
	(cell as Day).style(state)


static func stamp(cells: Array[Control], index: int) -> void:
	if index >= 0 and index < cells.size():
		(cells[index] as Day).stamp()


## 날짜 칸 상태를 받은 수 · 오늘 받을 수 있나로: 앞은 받음, 다음 칸은 오늘(또는 내일), 그 뒤는 later
static func day_state(index: int, claimed_count: int, can_claim_today: bool, more_left: bool) -> String:
	if index < claimed_count:
		return "claimed"
	if index == claimed_count and more_left:
		return "today" if can_claim_today else "next"
	return "later"


## 함께 주는 물건 [[pool, id], …]: 표의 "pool:id;…" 글 또는 서버 응답의 ["pool:id", …]
static func _items(reward: Dictionary) -> Array:
	var raw: Variant = reward.get("items", "")
	if raw is Array:
		var out := []
		for entry: Variant in raw:
			var bits := str(entry).split(":")
			if bits.size() == 2:
				out.append([bits[0], bits[1]])
		return out
	return GameDB.shop_items({ "items": str(raw) })


static func _tickets(reward: Dictionary) -> Dictionary:
	if reward.get("tickets") is Dictionary:
		return reward["tickets"]
	return GameDB.shop_tickets(reward)
