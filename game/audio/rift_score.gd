## 시공의 틈의 소리 (Sfx 의 자식): 벼락 → 금이 뻗을 때마다 한 겹씩 쌓이는 긴장 → 터지기 직전 음악이 숨을 죽임 → 유리가 터짐 → 닫힘. docs/SOUND.md 「긴 밤 — 시공의 틈」
extends Node

## 금이 뻗는 걸음(share × STEPS)마다 겹치는 소리: [이름, 높이]. gacha_charge 는 터지기 직전에 뚝 멈추게 낮춰 길이를 맞춘다
const STEPS := 7
const SWELL := { 2: ["raid_breath", 0.80], 4: ["raid_breath", 0.95], 5: ["gacha_tense", 0.90], 6: ["gacha_charge", 0.85], 7: ["gacha_tense", 1.35] }
## 터지기 직전 음악을 낮추는 크기(dB) · 낮추고 되돌리는 빠르기(dB/초) · 그대로 두는 가장 긴 초
const HUSH_DB := 16.0
const HUSH_FALL := 60.0
const HUSH_RISE := 20.0
const HUSH_SEC := 0.9

var _hush := 0.0
var _hush_left := 0.0


func _ready() -> void:
	set_process(false)
	Events.rift_stirred.connect(func(_world: Dictionary, _gate: String, _lead: float) -> void: Sfx.play("raid_bell_low"))
	Events.rift_struck.connect(func(at: Vector3) -> void: Sfx.play("rift_strike", at))
	Events.rift_cracked.connect(_on_cracked)
	Events.rift_strained.connect(_on_strained)
	Events.rift_opened.connect(_on_opened)
	Events.rift_trod.connect(func(at: Vector3, near: float) -> void: Sfx.play("land_earth_slam", at, 0.60 + 0.14 * near, 13.0 * (1.0 - near)))
	Events.rift_guarded.connect(func(at: Vector3) -> void: Sfx.play("land_earth_slam", at, 0.8))
	Events.rift_drawn.connect(func(at: Vector3) -> void: Sfx.play("raid_breath", at, 1.18))
	Events.rift_closed.connect(_on_closed)


func _on_cracked(at: Vector3, share: float) -> void:
	Sfx.play("rift_crack", at, 0.94 + 0.22 * share)
	var more: Array = SWELL.get(roundi(share * STEPS), [])
	if not more.is_empty():
		Sfx.play(str(more[0]), at, float(more[1]))


func _on_strained(at: Vector3) -> void:
	Sfx.play("gacha_beat", at)
	_hush_left = HUSH_SEC
	set_process(true)


func _on_opened(_world: Dictionary, _gate: String, _sec: float) -> void:
	_hush_left = 0.0
	Sfx.play("rift_shatter")
	Sfx.play("rift_crack", Vector3.INF, 0.86)
	Sfx.play("land_void_burst")


func _on_closed(_world: Dictionary, _gate: String, sealed: bool) -> void:
	Sfx.play("land_earth_slam" if sealed else "rift_shatter")
	if sealed:
		Sfx.play("gacha_burst")
	Sfx.play("resonance" if sealed else "raid_toll")


func _process(delta: float) -> void:
	_hush_left = maxf(0.0, _hush_left - delta)
	_hush = move_toward(_hush, HUSH_DB if _hush_left > 0.0 else 0.0, delta * (HUSH_FALL if _hush_left > 0.0 else HUSH_RISE))
	Sfx.music.soften(_hush)
	if _hush <= 0.0 and _hush_left <= 0.0:
		set_process(false)
