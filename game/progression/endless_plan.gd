## 무한 모드 「긴 밤」 규칙 (docs/DESIGN_ENDLESS.md): 고리(ring_sec 초) 번호 · 고리마다 오르는 배수 · 그 고리의 웨이브 시간표 · 열림 조건.
## 노드를 모르는 순수 계산 — 전투(battle.gd)는 고리가 바뀔 때 entries(다음 고리)를 스포너에 더하고, 테스트는 그대로 검증한다.
class_name EndlessPlan
extends RefCounted

const MODE := "endless"
## 보급 카드 일정을 미리 만들어 두는 고리 수 (8시간 — 그보다 긴 판은 없다)
const SUPPLY_RINGS := 480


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


## 그 고리의 등장 빠르기 배수 (rate_cap 까지)
static func rate_mul(ring: int) -> float:
	return minf(float(GameDB.bal("endless.rate_cap", 3.0)), pow(float(GameDB.bal("endless.rate_growth", 1.05)), maxi(0, ring - 1)))


## 그 고리의 시간표 (스포너 entries 모양, 시작 · 끝은 판 전체 기준 초) — 줄마다 hp · rate 배수가 붙는다
static func entries(ring: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base := ring_sec() * float(ring - 1)
	for row: Dictionary in GameDB.endless_waves:
		if not active(row, ring):
			continue
		out.append({ "start": base + float(row["start"]), "end": base + minf(float(row["end"]), ring_sec()), "monster": str(row["monster"]),
				"interval": float(row["interval"]), "count": int(row["count"]), "once": bool(row.get("once", false)),
				"gate": str(row.get("gate", "all")), "label": str(row.get("label", "")), "hp": hp_mul(ring), "rate": rate_mul(ring), "ring": ring })
	return out


## 그 줄이 그 고리에 나오나: from ~ to (0 = 끝까지), every 의 배수 고리만
static func active(row: Dictionary, ring: int) -> bool:
	var to := int(row.get("to_ring", 0))
	var every := int(row.get("every", 0))
	return ring >= int(row.get("from_ring", 1)) and (to == 0 or ring <= to) and (every <= 0 or ring % every == 0)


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
