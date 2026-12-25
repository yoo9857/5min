## 종의 파수꾼 전용 보고 형식과 로컬 판정. server/src/raid.ts와 동일한 규칙을 사용한다.
extends RefCounted

const RAID := "bell_warden"
const DIFFICULTY := "normal"
const REPORT_FIELDS := ["mode", "raid_id", "difficulty", "outcome", "circle_ratio", "hero_ratio", "boss_hp",
		"phase", "echoes", "attempts", "gold_earned", "kills", "rounds"]


static func today() -> String:
	if Gacha.date_override != "" or Gacha.server_day != "":
		return Gacha.today()
	var offset := int(GameDB.bal("backend.day_offset_hours", 9)) * 3600
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + offset)


static func record(book: Dictionary, version: int = 0) -> Dictionary:
	var records: Dictionary = book.get("records", {}) if book.get("records") is Dictionary else {}
	var key := str(version if version > 0 else int(GameDB.bal("boss.rules_version", 1)))
	return records.get(key, {}) if records.get(key) is Dictionary else {}


static func reward(book: Dictionary, day: String, rules: Dictionary) -> int:
	var first := 0 if bool(book.get("first_won", false)) else int(rules.get("first_coins", 500))
	var claimed: bool = str(book.get("daily_day", "")) == day or day in book.get("days", [])
	return first + (0 if claimed else int(rules.get("daily_coins", 100)))


## 오늘 남은 재화 받을 승리 수 (이길 때마다 rules.clear_reward, 하루 clears_per_day 번까지)
static func clears_left(book: Dictionary, day: String, rules: Dictionary) -> int:
	var clears: Dictionary = book.get("clears", {}) if book.get("clears") is Dictionary else {}
	return maxi(0, int(rules.get("clears_per_day", 0)) - int(clears.get(day, 0)))


static func report(victory: bool, summary: Dictionary) -> Dictionary:
	var body := { "battle_id": str(summary.get("raid_battle_id", "")), "victory": victory,
			"elapsed_ms": roundi(float(summary.get("survived_sec", -1.0)) * 1000.0) }
	for key: String in REPORT_FIELDS:
		if summary.has(key):
			body[key] = summary[key]
	return body.duplicate(true)


static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and float(value) >= low and float(value) <= high


static func valid(b: Dictionary, rules: Dictionary) -> bool:
	if b.get("mode") != "boss" or b.get("raid_id") != RAID or b.get("difficulty") != DIFFICULTY or b.get("gold_earned") != 0:
		return false
	if b.has("reward") or b.has("coins") or b.has("first_clear") or (b.has("rules_version") and b["rules_version"] != rules["rules_version"]):
		return false
	var cycle := roundi(float(rules["cycle_sec"]) * 1000.0)
	var most := roundi(float(rules["duration_sec"]) / float(rules["cycle_sec"]))
	var echo := roundi(float(rules["echo_sec"]) * 1000.0)
	var activate := roundi(float(rules["activate_sec"]) * 1000.0)
	var hold := roundi(float(rules["hold_sec"]) * 1000.0)
	var lock := roundi(float(rules["lock_sec"]) * 1000.0)
	if not _number(b.get("elapsed_ms"), 0, cycle * most) or int(b["elapsed_ms"]) != b["elapsed_ms"]:
		return false
	var ms := int(b["elapsed_ms"])
	if not _number(b.get("circle_ratio"), 0, 1) or not _number(b.get("hero_ratio"), 0, 1):
		return false
	if not b.get("rounds") is Array:
		return false
	var rounds: Array = b["rounds"]
	var boundary := rounds.size() * cycle
	if rounds.size() > most or b.get("attempts") != rounds.size() or ms < boundary - cycle + echo or ms > boundary + echo:
		return false
	var counts: Array[int] = []
	for group: Array in rules["waves"]:
		var count := 0
		for wave: Array in group:
			count += int(wave[3]) * int(wave[5])
		counts.append(count)
	var broken := 0
	var successes := 0
	var spawns := 0
	var last_broken := false
	var last_success := false
	var damaged := false
	for i: int in rounds.size():
		if not rounds[i] is Dictionary:
			return false
		var row: Dictionary = rounds[i]
		if not row.get("pads_ms") is Array or not row.get("broken") is bool or not row.get("success") is bool:
			return false
		var pads: Array = row["pads_ms"]
		var needed := 2 if broken == 2 else 1
		last_broken = bool(row["broken"])
		last_success = bool(row["success"])
		if pads.size() > needed or last_success != (pads.size() == needed) or (last_broken and not last_success):
			return false
		var last := i * cycle + activate
		for stamp: Variant in pads:
			if not _number(stamp, last + hold, i * cycle + lock) or int(stamp) != stamp:
				return false
			last = int(stamp)
		spawns += counts[broken]
		if last_success:
			successes += 1
			damaged = true
		if last_broken:
			broken += 1
			damaged = false
		if i + 1 < rounds.size() and (broken >= 3 or 3 - broken > most - 1 - i):
			return false
	var same_round := ms <= boundary
	if not same_round:
		if broken >= counts.size():
			return false
		spawns += counts[broken]
	if not _number(b.get("kills"), 0, spawns) or int(b["kills"]) != b["kills"] or b.get("echoes") != successes:
		return false
	var phase := mini(3, 1 + broken - int(same_round and last_broken))
	if b.get("phase") != phase and not (ms == boundary and last_broken and b.get("phase") == mini(3, 1 + broken)):
		return false
	var shells: Array = rules["shell_hp"]
	var remaining := 0.0
	for i: int in range(broken, shells.size()):
		remaining += float(shells[i])
	if not _number(b.get("boss_hp"), 0, remaining) or (not damaged and b.get("boss_hp") != remaining):
		return false
	if broken < 3 and float(b["boss_hp"]) <= remaining - float(shells[broken]):
		return false
	if broken == 3 and (not last_broken or not same_round or ms < cycle * 2 + echo):
		return false
	var victory := float(b["circle_ratio"]) > 0 and float(b["hero_ratio"]) > 0 and broken == 3
	var exhausted := 3 - broken > most - rounds.size() and (not last_success or ms >= boundary)
	var outcome := "exhausted" if exhausted else "quit"
	if ms == cycle * most:
		outcome = "timeout"
	if victory:
		outcome = "victory"
	if float(b["hero_ratio"]) == 0:
		outcome = "hero"
	if float(b["circle_ratio"]) == 0:
		outcome = "stone"
	return b.get("victory") == victory and b.get("outcome") == outcome


## 책의 복사본에만 반영한다. 로컬 지갑 변경과 함께 저장한 뒤에만 영수증을 회신한다.
static func settle(book: Dictionary, run: Dictionary, b: Dictionary) -> Dictionary:
	var rules: Dictionary = run["rules"]
	var version := int(rules["rules_version"])
	var entry := record(book, version)
	entry["plays"] = int(entry.get("plays", 0)) + 1
	entry["kills"] = int(entry.get("kills", 0)) + int(b["kills"])
	var day := str(run["start_day"])
	var receipt := { "error": "", "battle_id": run["battle_id"], "reward": 0, "claws": 0, "scales": 0, "gems": 0, "new_record": false, "start_day": day, "rules_version": version }
	if bool(b["victory"]):
		receipt["reward"] = reward(book, day, rules)
		if clears_left(book, day, rules) > 0:
			var clears: Dictionary = book.get_or_add("clears", {})
			var before := int(clears.get(day, 0))
			clears.clear()
			clears[day] = before + 1
			for key: String in rules.get("clear_reward", {}):
				receipt[key] = int(rules["clear_reward"][key])
		book["first_won"] = true
		book["daily_day"] = day
		var days: Array = book.get_or_add("days", [])
		if day not in days:
			days.append(day)
		entry["wins"] = int(entry.get("wins", 0)) + 1
		var best := int(entry.get("best_ms", 0))
		var ms := int(b["elapsed_ms"])
		var ratio := float(b["circle_ratio"])
		if best == 0 or ms < best or (ms == best and ratio > float(entry.get("best_ratio", 0))):
			entry["best_ms"] = ms
			entry["best_ratio"] = ratio
			receipt["new_record"] = true
	var records: Dictionary = book.get_or_add("records", {})
	records[str(version)] = entry
	return receipt
