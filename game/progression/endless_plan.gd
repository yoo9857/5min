## 무한 모드 「긴 밤」 규칙 (docs/DESIGN_ENDLESS.md): 고리(ring_sec 초) 번호 · 고리마다 오르는 배수 · 그 고리의 웨이브 시간표 · 시공의 틈 일정 · 열림 조건.
## 노드를 모르는 순수 계산 — 전투(battle.gd)는 고리가 바뀔 때 entries(다음 고리)를 스포너에 더하고, 테스트는 그대로 검증한다.
class_name EndlessPlan
extends RefCounted

const MODE := "endless"
## 보급 카드 일정을 미리 만들어 두는 고리 수 (8시간 — 그보다 긴 판은 없다)
const SUPPLY_RINGS := 480
## 이 안에 모든 종이 한 번은 나온다 (시험이 지킨다)
const FACE_RINGS := 20
## 로딩 화면에서 미리 읽는 고리 수. 나머지 종은 전투 중에 뒤에서 읽는다 (night_stream.gd)
const EARLY_RINGS := 3
## 전용 전장의 봉인 자리 수 (맵 json 의 rift 관문)
const SLOTS := 5
const WEEK_SEC := 604800
## 1970-01-01 은 목요일이라 월요일부터 세도록 민 초
const MONDAY := 259200


## 고리마다 한 번만 셈한다 (표를 다시 읽으면 비운다)
static var _leads: Dictionary[int, String] = {}


static func forget() -> void:
	_leads.clear()


static func ring_sec() -> float:
	return maxf(1.0, float(GameDB.bal("endless.ring_sec", 60.0)))


## 경과 초 → 지금 고리 (1 부터)
static func ring_at(elapsed: float) -> int:
	return int(floor(maxf(0.0, elapsed) / ring_sec())) + 1


## 다음 고리까지 남은 초
static func ring_left(elapsed: float) -> float:
	return ring_sec() * float(ring_at(elapsed)) - maxf(0.0, elapsed)


## 그 고리의 몬스터 체력 배수 (복리)
static func hp_mul(ring: int) -> float:
	return pow(float(GameDB.bal("endless.hp_growth", 1.12)), maxi(0, ring - 1))


## 문지기에게 더 붙는 체력 배수. keeper_from 고리까지는 1, 그 뒤로 무리보다 빨리 단단해진다
static func keeper_mul(ring: int) -> float:
	return pow(float(GameDB.bal("endless.rift.keeper_growth", 1.0)), maxi(0, ring - int(GameDB.bal("endless.rift.keeper_from", 1))))


## 그 고리의 등장 빠르기 배수 (rate_cap 까지)
static func rate_mul(ring: int) -> float:
	return minf(float(GameDB.bal("endless.rate_cap", 3.0)), pow(float(GameDB.bal("endless.rate_growth", 1.05)), maxi(0, ring - 1)))


## 그 고리에 태어난 마물의 방어력 (몸마다의 무게는 NightWard.armor_of). 받는 피해 × 100 / (100 + 방어력)
static func armor(ring: int) -> float:
	return float(GameDB.bal("endless.armor_per_ring", 0.0)) * pow(float(maxi(0, ring - 1)), float(GameDB.bal("endless.armor_curve", 1.0)))


## 그 고리에 태어난 마물의 공격 배수
static func damage_mul(ring: int) -> float:
	return pow(float(GameDB.bal("endless.damage_growth", 1.0)), maxi(0, ring - 1))


## 전투가 부르는 이름: 숲의 종은 그대로, 설원의 종은 "frost/yeti"
static func foe_id(row: Dictionary) -> String:
	var kin := str(row.get("kin", ""))
	return GameDB.FROST.KIN + kin if kin != "" else str(row["monster"])


## 이번 주의 번호. 틈이 열리는 순서와 자리가 주마다 바뀌고, 같은 주에는 모두가 같은 밤을 겪는다
static func week_of(unix: float) -> int:
	return int(floor((unix + float(MONDAY)) / float(WEEK_SEC)))


## 지금이 몇 번째 주인가: 서버의 월요일 0시(UTC + day_offset_hours)에 바뀐다. UTC 로 세면 한국의 월요일 0 ~ 9시에 지난주의 밤으로 싸우고 새 주 순위에 들어갔다
static func this_week() -> int:
	return week_of(ServerClock.now() + float(GameDB.bal("backend.day_offset_hours", 9)) * 3600.0)


## 그 고리에 열리는 틈: [{ at(판 전체 기준 초), world(GameDB.endless_rifts 의 한 줄), slot(몇 번째 봉인 자리) }] (없으면 빈 배열)
static func rifts(ring: int, week: int, slots: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var first := int(GameDB.bal("endless.rift.first_ring", 0))
	var every := maxi(1, int(GameDB.bal("endless.rift.every", 1)))
	var worlds := GameDB.endless_rifts.duplicate()
	if first <= 0 or ring < first or (ring - first) % every != 0 or worlds.is_empty() or slots <= 0:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(week)
	for i: int in range(worlds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Dictionary = worlds[i]
		worlds[i] = worlds[j]
		worlds[j] = swap
	var turn := floori(float(ring - first) / every)
	var start := rng.randi_range(0, slots - 1)
	var twins := 2 if ring >= int(GameDB.bal("endless.rift.twin_ring", 9999)) else 1
	for k: int in mini(twins, worlds.size()):
		out.append({ "at": ring_sec() * float(ring - 1) + float(GameDB.bal("endless.rift.at_sec", 15.0)) + float(k) * float(GameDB.bal("endless.rift.twin_gap", 6.0)),
				"world": worlds[(turn + k * 2) % worlds.size()], "slot": (start + turn * 2 + k * 3) % slots })
	return out


## 판에 나오는 종을 처음 나오는 차례로 (고리마다 그 고리의 틈까지). upto = 이 고리까지만 (0 = 모두)
static func faces(week: int, slots: int, upto := 0) -> Array[String]:
	var seen := {}
	for ring: int in range(1, (upto if upto > 0 else FACE_RINGS) + 1):
		for row: Dictionary in GameDB.endless_waves:
			if active(row, ring):
				seen[foe_id(row)] = true
		for rift: Dictionary in rifts(ring, week, slots):
			for key: String in ["first", "second", "keeper"]:
				seen[str(rift["world"][key])] = true
	var out: Array[String] = []
	out.assign(seen.keys())
	return out


## 그 고리의 시간표 (스포너 entries 모양, 시작 · 끝은 판 전체 기준 초) — 줄마다 hp · rate 배수가 붙는다
static func entries(ring: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base := ring_sec() * float(ring - 1)
	for row: Dictionary in GameDB.endless_waves:
		if not active(row, ring):
			continue
		out.append({ "start": base + float(row["start"]), "end": base + minf(float(row["end"]), ring_sec()), "monster": foe_id(row),
				"interval": float(row["interval"]), "count": int(row["count"]), "once": bool(row.get("once", false)),
				"gate": str(row.get("gate", "all")), "label": str(row.get("label", "")), "hp": hp_mul(ring), "rate": rate_mul(ring), "ring": ring })
	return out


## 그 고리에서 가장 많은 체력을 데려오는 종 (머리줄의 다음 적 · 설치 칸의 상성 화살표)
static func lead_foe(ring: int) -> String:
	if _leads.has(ring):
		return _leads[ring]
	var best := ""
	var most := 0.0
	for e: Dictionary in entries(ring):
		var runs := 1.0 if e["once"] else (float(e["end"]) - float(e["start"])) / float(e["interval"])
		var mass := float(GameDB.foe_def("", str(e["monster"]))["max_hp"]) * float(e["count"]) * runs
		if mass > most:
			most = mass
			best = str(e["monster"])
	_leads[ring] = best
	return best


## 그 줄이 그 고리에 나오나: from ~ to (0 = 끝까지), every 로 나눈 나머지가 phase 인 고리만
static func active(row: Dictionary, ring: int) -> bool:
	var to := int(row.get("to_ring", 0))
	var every := int(row.get("every", 0))
	return ring >= int(row.get("from_ring", 1)) and (to == 0 or ring <= to) and (every <= 0 or ring % every == int(row.get("phase", 0)))


## 보급 카드: 고리가 켜질 때마다 한 장
static func supply_times() -> Array:
	var out := []
	for i: int in SUPPLY_RINGS:
		out.append(ring_sec() * float(i + 1))
	return out


## 열렸나: unlock_stage 를 깼거나 개발자 모드
static func unlocked() -> bool:
	return Profile.dev_mode() or Profile.stage_stars(str(GameDB.bal("endless.unlock_stage", ""))) > 0


## "11:34" (한 시간이 넘으면 "1:02:05")
static func clock(sec: float) -> String:
	var s := int(maxf(0.0, sec))
	@warning_ignore("integer_division")
	var h := s / 3600
	@warning_ignore("integer_division")
	var m := s / 60 % 60
	return "%d:%02d:%02d" % [h, m, s % 60] if h > 0 else "%02d:%02d" % [m, s % 60]
