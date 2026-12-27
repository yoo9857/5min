## 뽑기 규칙 (로비 [뽑기] 탭): 묶음(pool) = character 캐릭터 · weapon 무기 · part 타워 재료.
## 확률은 data/source/gacha.csv 의 weight (그 묶음 안의 몫), 비용 · 천장은 balance.json gacha.pools.
## 천장(pity): 그 묶음의 가장 높은 등급이 pity − 1 번 연속 안 나왔으면 다음 한 번은 그 등급에서만 뽑는다 (나오면 0 으로).
## 시즌 (data/source/gacha_seasons.csv): 오늘 날짜가 start ~ end 안인 시즌이 열려 있다. 시즌마다 종류별 픽업(pick_*) 하나의 확률이 정확히 boost 배가 되고,
## 오른 만큼 같은 등급의 다른 물건에서 덜어 낸다 → 등급별 확률 합은 시즌과 상관없이 같다
## (rows() 가 곱해서 준다 → 확률표 · 뽑기 · 천장이 모두 그 값을 쓴다), 테마 색 · 분위기(motif)가 화면을 바꾼다. 시즌이 없는 날은 표 그대로.
## 화면은 pull() 만 부른다: 값 치르기(또는 하루 한 번 무료) → 뽑기 → Profile 에 보유 · 천장 기록. 결과 한 칸 = { item, rarity, new, count }.
class_name Gacha
extends RefCounted

const TAG := "Gacha"
const POOLS: Array[String] = ["character", "weapon", "part"]
## 등급: 낮은 것부터
const RARITY_RANK: Array[String] = ["common", "rare", "epic", "legend"]
const OK := ""
const ERR_POOL := "pool"
const ERR_SHORT := "short"
const DAY_SEC := 86400.0

## 오늘 날짜를 이것으로 본다 ("" = 기기 날짜). 테스트 · 증거 도구가 시즌을 고정할 때 쓴다
static var date_override := ""
## 서버가 마지막으로 알려 준 오늘 (http 모드). 켜져 있으면 today() 는 서버 기준(UTC + day_offset_hours)으로 시계를 따라가되
## 이 날보다 앞으로 가지 않는다 (게임을 켜 둔 채 자정이 지나도 출석 · 무료 뽑기가 열린다). "" = 기기 날짜
static var server_day := ""


static func config(pool: String) -> Dictionary:
	return GameDB.bal("gacha.pools", {}).get(pool, {})


## 그 묶음의 줄들 (지금 시즌의 픽업은 몫이 boost 배, pickup = true. 같은 등급의 나머지는 그만큼 고르게 준다)
static func rows(pool: String) -> Array:
	var pick := pickup(pool)
	var boost := float(season().get("boost", 1.0))
	var out: Array = []
	var picked := {}
	for row: Dictionary in GameDB.gacha:
		if str(row.get("pool", "")) != pool:
			continue
		var on := pick != "" and str(row["item"]) == pick
		out.append({ "pool": pool, "item": row["item"], "rarity": row["rarity"], "weight": float(row["weight"]), "pickup": on })
		if on:
			picked = out[-1]
	if picked.is_empty():
		return out
	var tier := 0.0
	for row: Dictionary in out:
		if row["rarity"] == picked["rarity"]:
			tier += float(row["weight"])
	var base := float(picked["weight"])
	var raised := minf(base * boost, tier)
	if tier <= base:
		return out
	for row: Dictionary in out:
		if row["rarity"] == picked["rarity"]:
			row["weight"] = raised if row["pickup"] else float(row["weight"]) * (tier - raised) / (tier - base)
	return out


## 그 날짜(YYYY-MM-DD)에 열려 있는 시즌 ({} = 없음)
static func season_at(date: String) -> Dictionary:
	for row: Dictionary in GameDB.gacha_seasons:
		if str(row["start"]) <= date and date <= str(row["end"]):
			return row
	return {}


static func season() -> Dictionary:
	return season_at(today())


## 오늘 뒤에 시작하는 가장 가까운 시즌 ({} = 없음)
static func next_season() -> Dictionary:
	for row: Dictionary in GameDB.gacha_seasons:
		if str(row["start"]) > today():
			return row
	return {}


static func season_name(row: Dictionary) -> String:
	return T.data("season", str(row.get("id", "")), "name", str(row.get("name", "")))


static func season_sub(row: Dictionary) -> String:
	return T.data("season", str(row.get("id", "")), "sub", str(row.get("sub", "")))


static func season_color(row: Dictionary, fallback: Color) -> Color:
	return Color.from_string(str(row.get("color", "")), fallback) if not row.is_empty() else fallback


## 오늘에서 그 날짜까지 남은 날 수 (오늘 = 0)
static func days_until(date: String) -> int:
	var from := Time.get_unix_time_from_datetime_string(today() + "T00:00:00")
	var to := Time.get_unix_time_from_datetime_string(date + "T00:00:00")
	return maxi(0, roundi((to - from) / DAY_SEC))


## 지금 시즌에 그 묶음에서 확률이 오른 물건 ("" = 없음)
static func pickup(pool: String) -> String:
	return str(season().get("pick_" + pool, ""))


static func rank(rarity: String) -> int:
	return RARITY_RANK.find(rarity)


## 그 묶음에서 가장 높은 등급 ("" = 빈 묶음)
static func top_rarity(pool: String) -> String:
	var best := ""
	for row: Dictionary in rows(pool):
		if rank(str(row["rarity"])) > rank(best):
			best = str(row["rarity"])
	return best


## 공개하는 확률표: [{ item, rarity, percent, pickup }] 높은 등급부터, 같은 등급은 픽업 먼저
static func rates(pool: String) -> Array[Dictionary]:
	var list := rows(pool)
	var total := 0.0
	for row: Dictionary in list:
		total += float(row["weight"])
	var out: Array[Dictionary] = []
	for row: Dictionary in list:
		out.append({ "item": str(row["item"]), "rarity": str(row["rarity"]), "percent": float(row["weight"]) / maxf(0.0001, total) * 100.0,
				"pickup": bool(row["pickup"]), "order": out.size() })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rate_key(a) < _rate_key(b))
	return out


## 확률을 적는 글 (소수 셋째 자리에서 반올림). "%.2f" 는 0.625 같은 딱 가운데 값을 기기마다 다르게 적어, 게임과 웹사이트의 확률이 달라 보일 수 있다
static func percent_text(percent: float) -> String:
	var cents := int(floorf(percent * 100.0 + 0.5 + 0.000001))
	return "%d.%02d%%" % [floori(cents / 100.0), cents % 100]


## 확률표 순서: 높은 등급 → 픽업 → 표에 적힌 순서
static func _rate_key(row: Dictionary) -> int:
	return -rank(str(row["rarity"])) * 10000 + (0 if bool(row["pickup"]) else 1000) + int(row["order"])


## 등급별 확률 합 { rarity: percent }
static func rarity_rates(pool: String) -> Dictionary:
	var out := {}
	for row: Dictionary in rates(pool):
		out[row["rarity"]] = float(out.get(row["rarity"], 0.0)) + float(row["percent"])
	return out


static func pity_limit(pool: String) -> int:
	return int(config(pool).get("pity", 0))


## 가장 높은 등급 확정까지 남은 횟수 (0 = 천장 없음)
static func pity_left(pool: String) -> int:
	var limit := pity_limit(pool)
	return maxi(1, limit - Profile.gacha_pity(pool)) if limit > 0 else 0


static func ten_count() -> int:
	return int(GameDB.bal("gacha.ten_count", 10))


static func cost(pool: String, count: int) -> int:
	return int(config(pool).get("one" if count <= 1 else "ten", 0))


static func currency(pool: String) -> String:
	return str(config(pool).get("currency", "coins"))


## 오늘의 무료 뽑기가 남았나
static func free_ready(pool: String) -> bool:
	return bool(GameDB.bal("gacha.free_daily", false)) and not rows(pool).is_empty() and Profile.gacha_free_day(pool) != today()


static func any_free() -> bool:
	return POOLS.any(func(pool: String) -> bool: return free_ready(pool))


## 하루가 바뀔 때까지 남은 초: 서버 날짜를 쓰고 있으면 서버 기준(UTC + backend.day_offset_hours 자정), 아니면 기기 자정
static func seconds_to_next_day() -> int:
	if server_day != "":
		var shifted := ServerClock.now() + int(GameDB.bal("backend.day_offset_hours", 9)) * 3600
		return int(DAY_SEC) - shifted % int(DAY_SEC)
	var now := Time.get_time_dict_from_system()
	return int(DAY_SEC) - (int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"]))


static func today() -> String:
	if date_override != "":
		return date_override
	if server_day != "":
		var shifted := ServerClock.now() + int(GameDB.bal("backend.day_offset_hours", 9)) * 3600
		var computed := Time.get_date_string_from_unix_time(shifted)
		return computed if computed > server_day else server_day
	return Time.get_date_string_from_system()


## count 번 뽑는다 (기록하지 않는 순수 계산). pity = 지금까지 최고 등급이 안 나온 횟수. → { items: [{ item, rarity }], pity }
static func roll(pool: String, count: int, rng: RandomNumberGenerator, pity: int) -> Dictionary:
	var list := rows(pool)
	var top := top_rarity(pool)
	var limit := pity_limit(pool)
	var items: Array[Dictionary] = []
	for i: int in count if not list.is_empty() else 0:
		var forced := limit > 0 and pity + 1 >= limit
		var from := list.filter(func(row: Dictionary) -> bool: return str(row["rarity"]) == top) if forced else list
		var row := _pick(from, rng)
		pity = 0 if str(row["rarity"]) == top else pity + 1
		items.append({ "item": str(row["item"]), "rarity": str(row["rarity"]), "pickup": bool(row["pickup"]) })
	return { "items": items, "pity": pity }


static func _pick(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for row: Dictionary in list:
		total += float(row["weight"])
	var at := rng.randf() * total
	for row: Dictionary in list:
		at -= float(row["weight"])
		if at < 0.0:
			return row
	return list[list.size() - 1]


## 실제 뽑기: 무료가 남았고 한 번이면 무료, 아니면 값을 치른다. → { error, items: [{ item, rarity, new, count }], free }
## 뽑기권이 count 장 이상 있으면 재화 대신 쓴다 (상점 스페셜 뽑기권)
static func ticket_ready(pool: String, count: int) -> bool:
	return Profile.tickets(pool) >= count


## 지금 누르면 무엇으로 치르나: free · ticket · pay (서버가 화면과 다르게 치르지 않게 함께 보낸다)
static func payment(pool: String, count: int) -> String:
	if count == 1 and free_ready(pool):
		return "free"
	return "ticket" if ticket_ready(pool, count) else "pay"


static func pull(pool: String, count: int, rng: RandomNumberGenerator) -> Dictionary:
	if not (pool in POOLS) or rows(pool).is_empty() or count < 1:
		GameLog.warn(TAG, "뽑을 수 없는 묶음 '%s' × %d" % [pool, count])
		return { "error": ERR_POOL, "items": [], "free": false }
	var free := count == 1 and free_ready(pool)
	var ticket := not free and ticket_ready(pool, count)
	if ticket:
		Profile.add_tickets(pool, -count)
	elif not free and not Profile.spend(currency(pool), cost(pool, count)):
		return { "error": ERR_SHORT, "items": [], "free": false }
	var rolled := roll(pool, count, rng, Profile.gacha_pity(pool))
	var items: Array[Dictionary] = []
	for got: Dictionary in rolled["items"]:
		var before := Profile.owned(pool, str(got["item"]))
		items.append({ "item": got["item"], "rarity": got["rarity"], "pickup": got["pickup"], "new": before == 0, "count": Profile.gain(pool, str(got["item"])) })
	Profile.record_gacha(pool, int(rolled["pity"]), today() if free else "")
	return { "error": OK, "items": items, "free": free }


## 물건 이름 (지금 언어)
static func item_name(pool: String, item: String) -> String:
	match pool:
		"character":
			return T.data("class", item, "name", str((GameDB.classes.get(item, {}) as Dictionary).get("name", item)))
		"weapon":
			return T.data("weapon", item, "name", str((GameDB.weapons.get(item, {}) as Dictionary).get("name", item)))
		HeroWings.POOL:
			return HeroWings.title(item)
	return T.data("part", item, "name", str((GameDB.tower_parts.get(item, {}) as Dictionary).get("name", item)))


## 물건 그림 (없으면 null → 화면이 도형으로 대신한다)
static func item_texture(pool: String, item: String) -> Texture2D:
	match pool:
		"character":
			return HeroLook.portrait(item)
		"weapon":
			return WeaponArt.of(item)
		HeroWings.POOL:
			return load("res://art/ui/icons/wings.png")
	return TowerArt.texture(TowerArt.art_id(item))


## 표의 그 물건이 실제로 있는가 (GameDB 가 읽을 때 거른다)
static func item_exists(pool: String, item: String) -> bool:
	match pool:
		"character":
			return GameDB.classes.has(item)
		"weapon":
			return GameDB.weapons.has(item)
		"part":
			return GameDB.tower_parts.has(item)
		HeroWings.POOL:
			return GameDB.wings.has(item)
	return false
