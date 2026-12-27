## 전투 정보 창의 표 (Battle.show_details): 기록 한 줄 · 타워와 용사의 지금 능력치 · 고른 보급 카드. 전투는 값을 줄 뿐이고, 줄과 칸으로 적는 것은 여기서 한다
class_name BattleLedger
extends RefCounted

## 표 머리 (글자 표 details.col.<키>, tower_row · details 의 값 순서와 같다)
const TOWER_COLUMNS: Array[String] = ["power", "interval", "range", "crit", "special"]
const HERO_COLUMNS: Array[String] = ["hp", "damage", "interval", "range", "move", "pierce"]


## 전투 정보 창의 내용: 기록 한 줄 · 타워 표(지금 능력치, 카드로 오른 값 표시) · 용사 표 · 고른 보급 카드
static func of(battle: Battle) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({ "chips": [[T.t("details.kills"), str(battle.kills)], [T.t("details.gold"), Hud.format_gold(battle._wallet.earned if battle._wallet else 0)], [T.t("details.towers"), str(battle._towers.size())]] })
	var tower_rows: Array[Dictionary] = []
	var deck: Array[Dictionary] = Battle.deck_basic()
	for hero_def: Dictionary in battle._hero_defs.values():
		deck.append(hero_def)
	for def: Dictionary in deck:
		var id := str(def["id"])
		var base := UpgradeSystem.compute(GameDB.towers.get(id, battle._hero_defs.get(id, {})), [], GameDB.bal("towers", {}))
		tower_rows.append({ "icon": Hud.TOWER_ICON % id, "name": T.data("tower", id, "short", T.data("tower", id, "name", T.data("hero_tower", id, "name", str(def.get("name", id))))), "values": tower_row(battle._tower_stats(id), base) })
	out.append({ "title": T.t("details.tower_title"), "table": { "columns": _columns(TOWER_COLUMNS), "rows": tower_rows }, "note": T.t("details.tower_note") })
	if not battle._players.is_empty():
		var hero: Player = battle._players[0]
		var st: Dictionary = hero.stats
		var values: Array[Dictionary] = []
		for text: String in ["%d/%d" % [ceili(hero.hp), roundi(float(st["max_hp"]))], str(roundi(float(st["damage"]))), T.t("details.sec", [String.num(hero.attack_interval(), 2)]),
				"%.1f" % float(st["attack_range"]), "%.1f" % float(st["move_speed"]), str(roundi(float(st["pierce"])))]:
			values.append({ "text": text })
		out.append({ "title": T.t("details.hero_title", [T.data("class", hero.class_id, "name", str(GameDB.get_class_def(hero.class_id).get("name", hero.class_id)))]), "table": { "columns": _columns(HERO_COLUMNS), "rows": [{ "values": values }] } })
	var card_lines: Array[Dictionary] = []
	if battle._upgrades != null:
		for t: Dictionary in battle._upgrades.taken():
			var card: Dictionary = t["card"]
			card_lines.append({ "badge": "×%d" % int(t["stack"]), "name": UpgradeSystem.card_name(card), "text": UpgradeSystem.card_desc(card) })
	out.append({ "title": T.t("details.cards_title"), "lines": card_lines, "empty": T.t("details.cards_empty") })
	return out


static func _columns(keys: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for key: String in keys:
		out.append(T.t("details.col." + key))
	return out


## 타워 표의 한 줄 (TOWER_COLUMNS 순서): 위력 · 간격 · 사거리 · 치명 · 특수. up = 기본값(base)보다 좋아진 값. 그 타워에 없는 능력은 "–"
static func tower_row(stats: Dictionary, base: Dictionary) -> Array[Dictionary]:
	var attack := str(stats.get("attack", "single"))
	var fights := attack != "heal" and attack != "slow"
	var power := { "text": Battle._power_text(float(stats["damage"])), "up": float(stats["damage"]) > float(base["damage"]) }
	if attack == "heal":
		power = { "text": "+" + Battle._power_text(float(stats["heal"])), "up": float(stats["heal"]) > float(base["heal"]) }
	elif attack == "slow":
		power = { "text": "%d%%" % roundi(float(stats["slow_ratio"]) * 100.0), "up": float(stats["slow_ratio"]) > float(base["slow_ratio"]) }
	var crit := float(stats.get("crit_chance", 0.0))
	var special: Array[String] = []
	var special_up := false
	if attack == "slow":
		special.append(T.t("details.sec", [String.num(float(stats["slow_sec"]), 1)]))
		special_up = float(stats["slow_sec"]) > float(base["slow_sec"])
	if float(stats.get("splash", 0.0)) > 0.0:
		special.append(T.t("details.splash", [String.num(float(stats["splash"]), 1)]))
		special_up = special_up or float(stats["splash"]) > float(base.get("splash", 0.0))
	if int(stats.get("extra_targets", 0)) > 0:
		special.append(T.t("details.chain", [int(stats["extra_targets"])]))
		special_up = true
	return [
		power,
		{ "text": T.t("details.sec", ["%.2f" % float(stats["interval"])]), "up": float(stats["interval"]) < float(base["interval"]) },
		{ "text": "%.1f" % float(stats["range"]), "up": float(stats["range"]) > float(base["range"]) },
		{ "text": "%d%%" % roundi(crit * 100.0) if fights else Hud.DETAILS_NONE, "up": fights and crit > float(base.get("crit_chance", 0.0)) },
		{ "text": _short_special(special), "up": special_up },
	]


## 특수 칸 글자: 하나면 그대로("폭발 1.6"), 둘 이상이면 첫 글자만 남겨 한 칸에 들어가게("폭 1.6 연 +2")
static func _short_special(parts: Array[String]) -> String:
	if parts.is_empty():
		return Hud.DETAILS_NONE
	if parts.size() == 1:
		return parts[0]
	var out: Array[String] = []
	for part: String in parts:
		var words := part.split(" ")
		out.append(words[0].left(1) + part.trim_prefix(words[0]) if words.size() > 1 else part)
	return " ".join(out)
