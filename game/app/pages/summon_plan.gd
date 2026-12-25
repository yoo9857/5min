## 소환 연출의 시간표: 사슬 세 개가 끊기는 시각 → (전설이면) 암전과 심장 소리 → 터짐 → 카드 나누기 → 보통 카드 뒤집기 → 남은 카드가 떨다 하나씩 공개.
## 그림(GachaReveal · SummonRite)과 소리 · 멈칫 · 진동이 모두 이 표의 시각만 본다. 난수가 없어 같은 결과는 늘 같은 장면이다.
## 규칙: 빛깔은 실제 결과보다 높게 보여 주지 않는다 (아깝게 놓친 것처럼 꾸미지 않는다). 수치는 balance gacha.reveal.
class_name SummonPlan
extends RefCounted

const LEGEND := "legend"
## 신호 · 충격이 이만큼 지난 뒤면(건너뛰었거나 한 프레임이 길었거나) 내지 않는다
const STALE_SEC := 0.25
## 심장이 두 번 뛰는 사이
const SECOND_BEAT := 0.17

var best := "common"
## 사슬이 끊기는 시각 셋 · 끊긴 뒤의 빛깔(등급) · 그때 빛깔이 올라갔나
var strikes: Array[float] = []
var tiers: Array[String] = []
var raised: Array[bool] = []
## 전설만: 마지막 사슬 뒤 불이 모두 꺼지는 시각 (없으면 -1)
var hush_at := -1.0
var burst_at := 0.0
var deal_at := 0.0
## 뒤집는 차례 (칸 번호). 보통 카드를 자리 순서대로 먼저, 높은 등급은 낮은 것부터 뒤에
var order: Array[int] = []
## 칸마다: 뒤집히는 시각 · 그 앞의 봉인 · 그 뒤의 그림자 · 컷인(그림자 포함)
var reveal_at: Array[float] = []
var seals: Array[float] = []
var teases: Array[float] = []
var cuts: Array[float] = []
## 높은 카드만 남아 조명이 내려가는 시각 (없으면 -1)
var gather_at := -1.0
var done_at := 0.0
## 심장이 뛰는 시각
var beats: Array[float] = []
## 소리 { at, sound, pitch, buzz(손에 오는 세기, 심장만) } · 충격 { at, hold(멈칫 초), punch(흔들림 0..1) }
var cues: Array[Dictionary] = []
var hits: Array[Dictionary] = []

## 누르면 건너갈 곳 (x = 그 시각, y = 이때부터 눌러도 된다)
var _stops: Array[Vector2] = []
var _cfg: Dictionary


## voices = 칸마다 공개되는 순간의 목소리 이름 (없으면 ""), lone_hero = 용사 한 명만 뽑아 등급이 낮아도 가까이 보여 준다
func _init(rarities: Array[String], voices: Array[String], cfg: Dictionary, lone_hero: bool) -> void:
	_cfg = cfg
	for rarity: String in rarities:
		if Gacha.rank(rarity) > Gacha.rank(best):
			best = rarity
	_bind_star()
	_deal(rarities, voices, lone_hero)
	cues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func _cue(at: float, sound: String, pitch := 1.0) -> void:
	cues.append({ "at": at, "sound": sound, "pitch": pitch })


func _hit(at: float, hold: String, punch: float) -> void:
	hits.append({ "at": at, "hold": _n(hold), "punch": punch })


## 쿵 — 쿵: 둘째 박동은 조금 낮고 약하게 (thump 의 그림과 같은 간격)
func _beat(at: float) -> void:
	beats.append(at)
	_cue(at, "gacha_beat")
	cues[cues.size() - 1]["buzz"] = _n("beat_buzz")
	_cue(at + SECOND_BEAT, "gacha_beat", 0.86)
	cues[cues.size() - 1]["buzz"] = _n("beat_buzz") * 0.6


## 별을 묶은 사슬 셋: 끊길 때마다 빛깔이 결과를 향해 한 칸씩 오른다
func _bind_star() -> void:
	var gaps: Array = _cfg.get("strike_gaps", [1.0, 1.15])
	var at := _n("strike_first_sec")
	var before := 0
	for i: int in 3:
		var rank := mini(Gacha.rank(best), mini(i + 1, 2))
		_stops.append(Vector2(at, 0.0 if i == 0 else strikes[i - 1] + _n("strike_min_sec")))
		strikes.append(at)
		tiers.append(Gacha.RARITY_RANK[rank])
		raised.append(rank > before)
		before = rank
		_cue(at, "gacha_chain", 1.0 + 0.09 * i)
		if raised[i]:
			_cue(at + 0.02, "gacha_rise", 1.0 + 0.14 * i)
		_hit(at, "strike_hold_sec", 0.62 + 0.14 * i)
		if i < 2:
			at += float(gaps[i])
	_beat(strikes[0] + 0.5)
	_cue(strikes[1] + 0.08, "gacha_charge")
	_beat(strikes[1] + 0.42)
	_beat(strikes[1] + 0.84)
	if best == LEGEND:
		hush_at = strikes[2] + 0.09
		burst_at = hush_at + _n("hush_sec")
		_cue(hush_at, "gacha_hush")
		_cue(hush_at + 0.03, "gacha_beat", 0.62)
		_beat(hush_at + 0.34)
		_beat(hush_at + 0.86)
		var split := _n("crack_sec")
		_cue(burst_at - split, "gacha_crack")
		_stops.append(Vector2(burst_at, burst_at))
	else:
		burst_at = strikes[2] + _n("burst_lag_sec")
		_stops.append(Vector2(burst_at, strikes[2] + 0.12))
	_cue(burst_at, "gacha_burst")
	_hit(burst_at, "burst_hold_sec", 1.0 if best == LEGEND else 0.7)


func _deal(rarities: Array[String], voices: Array[String], lone_hero: bool) -> void:
	var count := rarities.size()
	deal_at = burst_at + _n("burst_sec") * 0.35
	var start := deal_at + maxf(0.0, count - 1.0) * _n("deal_gap") + _n("deal_sec") + 0.08
	for list: Array in [reveal_at, seals, teases, cuts]:
		list.resize(count)
		list.fill(0.0)
	var high: Array[int] = []
	for i: int in count:
		if is_high(rarities[i]):
			high.append(i)
		else:
			order.append(i)
	high.sort_custom(func(a: int, b: int) -> bool:
		var ra := Gacha.rank(rarities[a])
		var rb := Gacha.rank(rarities[b])
		return ra < rb if ra != rb else a < b)
	_stops.append(Vector2(start, burst_at + 0.2))
	for k: int in order.size():
		var i := order[k]
		var at := start + _n("flip_sec") * 0.5
		reveal_at[i] = at
		_cue(at, "gacha_card", 1.0 + 0.055 * minf(k, 9.0))
		done_at = at + _n("flip_sec") * 0.5
		start += _n("flip_gap")
		if lone_hero:
			cuts[i] = _n("solo_hero_sec")
			done_at = at + cuts[i]
			_cue(at + 0.25, voices[i])
	if high.is_empty():
		_stops.append(Vector2(done_at, 0.0))
		return
	if not order.is_empty():
		gather_at = done_at
		_cue(gather_at, "gacha_tense")
		start = gather_at + _n("gather_sec")
	for i: int in high:
		start = _unseal(i, start, rarities[i] == LEGEND, count > 1, voices[i])
	order.append_array(high)


## 높은 등급 한 장: 봉인(떨며 떠오름 → 전설은 한 번 더 암전) → 터짐 → 그림자 → 정체
func _unseal(i: int, start: float, legend: bool, group: bool, voice: String) -> float:
	var kind := "legend_" if legend else ""
	seals[i] = _n(kind + "seal_sec") if group else _n("solo_seal_sec")
	teases[i] = _n(kind + "tease_sec")
	cuts[i] = teases[i] + _n(kind + "cutin_sec")
	var at := start + seals[i]
	var shown := at + teases[i]
	reveal_at[i] = at
	_cue(at - 0.65, "gacha_seal")
	if double_seal(i, legend):
		_beat(start + seals[i] * 0.47)
		_beat(start + seals[i] * 0.62)
		_cue(start + seals[i] * 0.70, "gacha_crack")
		_hit(start + seals[i] * 0.70, "strike_hold_sec", 0.7)
	_cue(at, "gacha_chain", 1.3)
	_hit(at, "strike_hold_sec", 0.75)
	_cue(shown, "gacha_legend" if legend else "gacha_rare")
	_hit(shown, "reveal_hold_sec", 1.0 if legend else 0.66)
	if not legend:
		_cue(shown + 0.05, "gacha_card", 0.72)
	if voice != "":
		_cue(shown + 0.42, voice)
	_stops.append(Vector2(start, gather_at + 0.3))
	_stops.append(Vector2(at, start + seals[i] * (0.78 if double_seal(i, legend) else 0.35)))
	_stops.append(Vector2(shown, at + 0.2))
	done_at = at + cuts[i]
	_stops.append(Vector2(done_at - _n("return_sec"), shown + _n("cut_min_sec")))
	return done_at + 0.04


## 여러 장 가운데 나온 전설은 카드에서 한 번 더 암전한다 (한 장만 뽑았으면 별에서 이미 했다)
func double_seal(i: int, legend: bool) -> bool:
	return legend and seals[i] >= _n("legend_seal_sec")


func is_high(rarity: String) -> bool:
	return Gacha.rank(rarity) >= Gacha.rank(str(_cfg.get("hold_rarity", "epic")))


## 화면을 눌렀다: 다음 고비로 건너간 시각 (아직 눌러도 소용없으면 그대로)
func leap(t: float) -> float:
	for stop: Vector2 in _stops:
		if stop.x > t + 0.02:
			return stop.x if t >= stop.y else t
	return done_at


## [건너뛰기]: 아직 못 본 전설이 있으면 그 카드의 봉인부터, 없으면 끝
func leap_out(t: float, rarities: Array[String]) -> float:
	for i: int in order:
		if rarities[i] == LEGEND and t < reveal_at[i] - seals[i]:
			return reveal_at[i] - seals[i]
	return done_at


## 멈칫까지 더한 실제 길이 (초)
func length() -> float:
	var sum := done_at
	for hit: Dictionary in hits:
		sum += float(hit["hold"])
	return sum


## 심장 박동의 세기 0..1 (쿵 — 쿵)
func pulse(t: float) -> float:
	var power := 0.0
	for at: float in beats:
		power = maxf(power, thump(t - at))
	return power


static func thump(age: float) -> float:
	if age < 0.0 or age > 1.0:
		return 0.0
	return maxf(exp(-9.0 * age), 0.7 * exp(-9.0 * (age - SECOND_BEAT)) if age >= SECOND_BEAT else 0.0)
