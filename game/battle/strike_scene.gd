## 조각(StrikeParts)에 땅을 더한 한 장면: 솟는 물체(SkillMatter) · 물체가 바꾼 땅(SkillBed) · 갈라진 땅(FoeScars)까지 한 목록으로 겹친다.
## 용사 기술(HeroFx)과 타워(TowerFx)가 저마다 제 묶음으로 쓴다. 무엇을 언제 겹칠지는 설정 파일이 정한다. 피해와 판정에는 관여하지 않는다.
extends "res://game/battle/strike_parts.gd"

const MATTER := preload("res://game/battle/skill_matter.gd")
const SCARS := preload("res://game/battle/foe_scars.gd")
const BEDS := preload("res://game/battle/skill_bed.gd")
## 판정 반경에 견준 값으로 적는 조각의 길이들
const BY_RADIUS: Array[String] = ["radius", "span"]
enum { FEET = 111 }
## 솟는 자리마다 발치를 덮으며 피어오르는 것의 색
const FOOT_TONE := { "ice": Color("c4e6ff"), "rock": Color("b3916a"), "thorn": Color("8f8d5c"), "water": Color("d6f4ff") }
const FOOT_SEC := 0.5
## 물질마다 발밑 땅이 바뀌는 넓이 (물체의 폭에 견준 값, 더하는 월드 길이)
const BED_WIDE := { "ink": Vector2(1.5, 0.35) }

var matter := MATTER.new()
var beds := BEDS.new()
var scars := SCARS.new()
var _root: Node3D


func setup(root: Node3D) -> void:
	super(root)
	_root = root
	matter.setup(root)
	beds.setup(root)
	scars.setup(root)


func clear() -> void:
	super()
	matter.clear()
	beds.clear()
	scars.clear()


func tick(delta: float, cam: Camera3D, hero: Player) -> void:
	super(delta, cam, hero)
	matter.tick(delta)
	beds.tick(delta)
	scars.tick(delta)


## 설정의 조각 목록에서 색 글자를 색으로 바꿔 둔다
static func read_tones(parts: Array) -> void:
	for part: Dictionary in parts:
		if part.has("tone"):
			part["tone"] = Color.html(str(part["tone"]))


## 조각 목록 하나를 at(발밑)에 펼친다. def 의 lift = 가슴 높이, fire = 불의 정도. tip = 무기 끝 · 포구, lead = 첫 타격이 떨어지기까지,
## way = 때린 방향, follow = 따라갈 유닛 (없으면 그 자리)
func stage(parts: Array, def: Dictionary, at: Vector3, radius: float, hue: Color, tip: Vector3, lead: float, way: Vector3, follow: Node3D) -> void:
	var fire := float(def.get("fire", 0.0))
	var scene: Array[Dictionary] = []
	var life := 0.05
	for part: Dictionary in parts:
		var tone: Color = part.get("tone", hue)
		match str(part["kind"]):
			"grow":
				_erupt(at, part, radius, tone, matter.ring(at, part, radius, tone))
			"under":
				_under(at, part, radius, tone)
			"drop":
				matter.drop(_sky_point(at, part), at, maxf(0.05, lead), part, tone)
			"licks":
				_catch(at, part, radius, tone, fire)
			"scar":
				scars.add(at, tone, radius * float(part.get("size", 1.0)), float(part.get("sec", 1.2)))
			"halo":
				halo(at, radius, tone, float(part.get("sec", 0.8)), follow)
			"spirit":
				_call_up(part, at, tone, follow, tip, lead, float(part.get("fire", fire)))
			_:
				var piece := part.duplicate()
				for key: String in BY_RADIUS:
					if piece.has(key):
						piece[key] = float(piece[key]) * radius
				if str(piece["kind"]) == "comet":
					piece["from"] = _sky_point(at, part) if part.has("high") else tip
					piece["sec"] = maxf(0.05, lead)
				scene.append(piece)
				life = maxf(life, float(piece.get("lag", 0.0)) + float(piece.get("sec", 0.4)))
	if scene.is_empty():
		return
	var more := { "def": { "lift": float(def.get("lift", 0.6)), "parts": scene }, "way": way, "tip": tip }
	if follow != null:
		more["follow"] = follow
	_start(STRIKE, at, life, hue, fire, more)


## 수호령을 부르는 조각 (용사 기술만 쓴다)
func _call_up(_part: Dictionary, _at: Vector3, _tone: Color, _follow: Node3D, _tip: Vector3, _lead: float, _fire: float) -> void:
	pass


func _draw(run: Dictionary, t: float) -> void:
	if int(run["recipe"]) == FEET:
		_draw_feet(run)
	else:
		super(run, t)


## 솟은 물체를 땅과 잇는다: 발밑의 땅이 그 물질로 바뀌고(beds), 뚫고 나온 자리에서 서리 · 흙먼지 · 기운이 피어 발치를 덮는다.
## bed = 가운데 땅까지 한 장으로 바꾸는 반경의 몫
func _erupt(at: Vector3, part: Dictionary, radius: float, tone: Color, pieces: Array[Dictionary]) -> void:
	var made := str(part.get("set", "ice"))
	var stay := float(part.get("hold", 0.5)) + float(part.get("fade", 0.3))
	var broad: Vector2 = BED_WIDE.get(made, Vector2(1.15, 0.25))
	if not bool(part.get("one_bed", false)):
		for piece: Dictionary in pieces:
			beds.lay(piece["at"], made, absf(float(piece["wide"])) * broad.x + broad.y, stay, tone, -float(piece["age"]))
	if part.has("bed"):
		beds.lay(at, made, radius * float(part["bed"]), stay, tone, float(part.get("lag", 0.0)))
	var last := 0.0
	for piece: Dictionary in pieces:
		last = maxf(last, -float(piece["age"]))
	_start(FEET, at, last + FOOT_SEC, tone, 0.0, { "pieces": pieces, "set": made })


func _draw_feet(run: Dictionary) -> void:
	var made := str(run["set"])
	var smoke: bool = not FOOT_TONE.has(made)
	var tone: Color = FOOT_TONE.get(made, run["hue"])
	_ink = made == "ink"
	for piece: Dictionary in run["pieces"]:
		var k := float(piece["age"]) / FOOT_SEC
		if k <= 0.0 or k >= 1.0:
			continue
		var wide := absf(float(piece["wide"]))
		var seed := float(piece["seed"])
		var at: Vector3 = piece["at"] + _up * (0.06 * wide + 0.2 * k)
		var size := Vector2(1.6, 0.8) * wide * (0.5 + 0.7 * sqrt(k))
		_quad(int(Kind.SMOKE) if smoke else int(DUST), at, _right, _up, size, 0.25 + 0.7 * k, seed, (0.6 if smoke else 0.7) * (1.0 - k) * minf(1.0, k * 8.0) * sqrt(beds.veil), tone, 0.0)
		if smoke and k < 0.55 and seed < 0.4:
			_tongue(piece["at"] - _up * 0.1, Vector2(wide * 0.8, wide * 1.5 * sin(PI * k / 0.55)), (seed - 0.5) * 0.8, k, seed, 1.0 - k / 0.55, run["hue"], 0.0)


func _sky_point(at: Vector3, part: Dictionary) -> Vector3:
	return at + _right * float(part.get("side", 3.4)) + _up * float(part.get("high", 9.0))


## 맞은 마물의 발밑에 하나씩 (가까운 것부터 n 마리). 키는 그 마물의 키에 맞춘다
func _under(at: Vector3, part: Dictionary, radius: float, tone: Color) -> void:
	if _root == null or not _root.is_inside_tree():
		return
	var left := int(part.get("n", 8))
	for foe: Monster in Foes.ranked(_root.get_tree(), at, radius, false):
		if left <= 0:
			return
		left -= 1
		var side := signf(foe.global_position.x - at.x)
		var piece := matter.add(foe.global_position + Vector3(_rng.randf_range(-0.15, 0.15), 0.0, 0.3), part, tone,
				minf(2.4, foe.visual_height * float(part.get("tall", 0.7))), side, float(part.get("lag", 0.0)) + _rng.randf() * 0.05)
		beds.lay(piece["at"], str(part.get("set", "ice")), absf(float(piece["wide"])) * 1.1 + 0.2, float(piece["hold"]) + float(piece["fade"]), tone, -float(piece["age"]))


## 맞은 마물 몇 마리의 몸에 불이 붙는다 (가까운 것부터 on 마리, 그 마물을 따라다닌다)
func _catch(at: Vector3, part: Dictionary, radius: float, tone: Color, fire: float) -> void:
	if _root == null or not _root.is_inside_tree():
		return
	var left := int(part.get("on", 5))
	for foe: Monster in Foes.ranked(_root.get_tree(), at, radius, false):
		if left <= 0:
			return
		left -= 1
		var piece := part.duplicate()
		piece["tall"] = foe.visual_height
		_start(STRIKE, foe.global_position, float(part.get("lag", 0.0)) + float(part.get("sec", 0.8)), tone, float(part.get("fire", fire)),
				{ "def": { "lift": 0.0, "parts": [piece] }, "way": Vector3.RIGHT, "follow": foe })
