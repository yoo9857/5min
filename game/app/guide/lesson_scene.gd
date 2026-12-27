## 수업의 움직이는 그림: 게임에 이미 있는 그림(용사 · 마물 · 타워 · 스킬)으로 규칙을 짧은 장면으로 보여 준다. 글을 읽지 않아도 뜻이 통해야 한다.
## 520×220 칸에 그리고 놓인 크기에 맞춰 줄인다 (가이드북 · 로비 쪽지 · 전투 도움말이 같이 쓴다). 수업 = SCENES, 한 바퀴 도는 초.
class_name LessonScene
extends Control

const WeaponCard := preload("res://game/app/pages/weapon_card.gd")
const SLOT := preload("res://game/ui/hud/build_slot.gd")
const AREA := Vector2(520, 220)
const SCENES := { "fight": 4.2, "build": 4.6, "supply": 3.8, "mix": 4.5, "enhance": 4.8, "summon": 4.2, "weapon": 4.0, "resonance": 5.0, "craft": 5.0, "stars": 4.2,
		"gate": 3.2, "special": 3.6, "hunted": 3.6, "skill": 3.4, "boss": 4.4, "finish": 5.0, "keys": 4.2, "match": 5.0, "endless": 5.0, "graduate": 4.6 }
const GOLD := Color("ffd873")
const INK := Color("0b1530")
const GROUND := 184.0
const SPRITE := "res://art/sprites/%s/frame_00.png"
const SUPPLY := "res://art/ui/supply/%s.png"
const RAYS := "res://art/gacha/rays_stage.png"
const STONE := "res://art/ui/battle/icon_stone.png"
const COIN := "res://art/ui/icons/coin.png"
const CARD_BACK := "res://art/gacha/card_back.png"
const CIRCLE := "res://art/gacha/circle.png"
const FOREST := "res://art/story/ch_forest.jpg"
const HALL := "res://art/gacha/summon_bg.jpg"
## 방 안에서 벌어지는 장면 (나머지는 숲)
const INDOORS: Array[String] = ["supply", "mix", "enhance", "summon", "resonance", "craft", "stars", "skill", "graduate"]
## 풀밭 · 흙길 = 전투의 바닥 그림 (한 장이 TILE 만큼)
const GRASS := "res://art/terrain/forest/grass.png"
const ROAD := "res://art/terrain/forest/road.png"
const TILE := 360.0
const HAND := "res://art/ui/guide/hand.svg"
const SEAL := "res://art/story/seal_clear.png"
const GATE := "res://art/ui/guide/gate.png"
const HERO_CARD := "res://art/collection/cards/%s.jpg"
const STARS: Array[String] = ["res://art/story/star_off.png", "res://art/story/star_on.png"]
## 떼 → 캐논, 단단한 적 → 레이저, 빠른 적 → 얼음
const MATCHES := [["goblin", 3, "cannon"], ["iron_pangolin", 1, "laser"], ["bat", 1, "ice"]]

## 전투 안 장면이 쓰는 큰 그림: 싸우는 동안 처음 읽으면 멈칫하므로 BattleTips 가 하나씩 뒤에서 미리 받아 둔다
const BATTLE_ART: Array[String] = [GRASS, ROAD, FOREST, HALL, RAYS, STONE, CARD_BACK, SUPPLY % "arrow_dmg", SUPPLY % "cannon_blast", SUPPLY % "ice_slow", GATE, HAND]

var scene := ""
var clock := 0.0
var _held := {}
var _hero := ""
var _weapon := ""
var _skill := ""
var _base := Transform2D.IDENTITY


func _init(side := AREA) -> void:
	custom_minimum_size = side
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## 장면을 바꾼다. 용사 · 무기는 지금 내 것으로 (공명은 그 용사와 실제로 통하는 무기)
func play(id: String) -> void:
	scene = id
	clock = 0.0
	_hero = Profile.selected_class()
	_weapon = pair_of(_hero)
	_skill = ""
	for skill: String in HeroSkills.shared(HeroSkills.of(GameDB.classes[_hero], 0), HeroSkills.of(GameDB.weapons.get(_weapon, {}), 0)):
		_skill = skill
	queue_redraw()


## 그 용사와 같은 기술을 가진 무기: 가진 것 먼저, 없으면 바로 공명하는 것을 예로
static func pair_of(hero: String) -> String:
	var best := ""
	var top := 0
	for id: String in GameDB.weapons:
		var bond := WeaponCard.resonance_of(hero, id)
		if bool(GameDB.weapons[id].get("starter", false)) or bond == WeaponCard.Resonance.NONE:
			continue
		var score := 1 + int(bond == WeaponCard.Resonance.NOW) + 2 * int(Profile.owned("weapon", id) > 0)
		if score > top:
			best = id
			top = score
	return best


func _process(delta: float) -> void:
	if scene == "" or not is_visible_in_tree():
		return
	clock = fposmod(clock + delta, float(SCENES[scene]))
	queue_redraw()


func _draw() -> void:
	if scene == "":
		return
	var k := minf(size.x / AREA.x, size.y / AREA.y)
	_base = Transform2D(0.0, Vector2.ONE * k, 0.0, (size - AREA * k) * 0.5)
	draw_set_transform_matrix(_base)
	var from := (Vector2.ZERO - _base.origin) / k
	var whole := Rect2(from, size / k)
	_backdrop(whole)
	call("_play_" + scene, clock)
	draw_set_transform_matrix(_base)
	var fade := 1.0 - minf(smoothstep(0.0, 0.18, clock), 1.0 - smoothstep(float(SCENES[scene]) - 0.18, float(SCENES[scene]), clock))
	draw_rect(whole, Color(INK, 0.7 * fade))
	draw_rect(whole, Color(GOLD, 0.75), false, 5.0)


## 뒤 배경: 게임의 배경 그림을 칸에 맞춰 자르고, 앞의 그림이 살도록 밤빛으로 덮는다
func _backdrop(whole: Rect2) -> void:
	var inside := scene in INDOORS
	var tex := _tex(HALL if inside else FOREST)
	if tex != null:
		var part := Vector2(tex.get_size().x, tex.get_size().x * whole.size.y / whole.size.x)
		draw_texture_rect_region(tex, whole, Rect2(Vector2(0.0, (tex.get_size().y - part.y) * (0.42 if inside else 0.3)), part))
	var top := Color("1c3a78", 0.62)
	var low := Color("0b1530", 0.86 if inside else 0.8)
	draw_polygon(PackedVector2Array([whole.position, Vector2(whole.end.x, whole.position.y), whole.end, Vector2(whole.position.x, whole.end.y)]), PackedColorArray([top, top, low, low]))


## 미리 받아 둔 그림을 건넨다
func hold(path: String, tex: Texture2D) -> void:
	_held[path] = tex


func _tex(path: String) -> Texture2D:
	if not _held.has(path):
		_held[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _held[path]


## 그림 하나: at = 가운데, height = 높이. tint 로 흐리게, turn 으로 돌리고, squeeze 로 가로를 접는다 (음수면 뒤집힘).
## 받은 그림은 여기서 붙들어 둔다 — 그리는 중에 읽은 그림은 놓으면 그려지기 전에 풀려 흰 네모가 된다
func _pic(tex: Texture2D, at: Vector2, height: float, tint := Color.WHITE, turn := 0.0, squeeze := 1.0) -> void:
	if tex == null or height <= 0.0:
		return
	_held[tex.resource_path] = tex
	var whole := tex.get_size()
	var side := Vector2(whole.x * height / whole.y, height)
	draw_set_transform_matrix(_base * Transform2D(turn, Vector2(squeeze, 1.0), 0.0, at))
	draw_texture_rect(tex, Rect2(-side * 0.5, side), false, tint)
	draw_set_transform_matrix(_base)


## 땅에 선 것: at.y = 발바닥
func _stand(path: String, x: float, height: float, tint := Color.WHITE, squeeze := 1.0) -> void:
	_oval(Vector2(x, GROUND), Vector2(height * 0.32, height * 0.08), Color(INK, 0.35 * tint.a))
	_pic(_tex(path), Vector2(x, GROUND - height * 0.5), height, tint, 0.0, squeeze)


## 왼쪽(수호석)으로 걸어오는 적: 그림은 오른쪽을 보고 있으므로 뒤집고, 걸음마다 살짝 뜬다
func _foe(id: String, x: float, height: float) -> void:
	_oval(Vector2(x, GROUND), Vector2(height * 0.32, height * 0.08), Color(INK, 0.35))
	_pic(_tex(SPRITE % id), Vector2(x, GROUND - height * 0.5 - absf(sin(clock * 7.0)) * 4.0), height, Color.WHITE, 0.0, -1.0)


func _hero_at(x: float, height: float, lift := 0.0, tint := Color.WHITE, squeeze := 1.0) -> void:
	_oval(Vector2(x, GROUND), Vector2(height * 0.3, height * 0.07), Color(INK, 0.35))
	_pic(HeroLook.portrait(_hero), Vector2(x, GROUND - height * 0.5 - lift), height, tint, 0.0, squeeze)


func _oval(at: Vector2, half: Vector2, hue: Color, line := 0.0) -> void:
	if minf(half.x, half.y) < 0.5:
		return
	var ring := PackedVector2Array()
	for i: int in 33:
		ring.append(at + Vector2(cos(TAU * i / 32.0), sin(TAU * i / 32.0)) * half)
	if line > 0.0:
		draw_polyline(ring, hue, line, true)
	else:
		ring.remove_at(32)
		draw_colored_polygon(ring, hue)


func _meadow() -> void:
	_land(GRASS, GROUND - 46.0, GROUND + 130.0, 26.0, Color(0.44, 0.56, 0.50), Color(0.80, 0.88, 0.62))


## 풀밭을 가로지르는 흙길
func _road(top: float, tall: float) -> void:
	_land(ROAD, top - 5.0, top + tall + 5.0, 7.0, Color(0.72, 0.68, 0.62), Color(1.0, 0.95, 0.82), true)


## 전투의 바닥 그림을 눕혀 깐다. 위 가장자리(길은 아래도)는 melt 만큼 뒤에 녹는다
func _land(path: String, top: float, low: float, melt: float, far: Color, near: Color, both := false) -> void:
	var tex := _tex(path)
	if tex == null:
		return
	var lines: Array[float] = [top, top + melt, low - melt if both else low, low]
	var tones: Array[Color] = [Color(far, 0.0), far, near, Color(near, 0.0) if both else near]
	for tile: int in 5:
		var left := -440.0 + tile * TILE
		for i: int in (3 if both else 2):
			var a := lines[i]
			var b := lines[i + 1]
			draw_polygon(PackedVector2Array([Vector2(left, a), Vector2(left + TILE, a), Vector2(left + TILE, b), Vector2(left, b)]),
					PackedColorArray([tones[i], tones[i], tones[i + 1], tones[i + 1]]),
					PackedVector2Array([Vector2(0, (a - top) / TILE * 2.0), Vector2(1, (a - top) / TILE * 2.0), Vector2(1, (b - top) / TILE * 2.0), Vector2(0, (b - top) / TILE * 2.0)]), tex)


func _rays(at: Vector2, height: float, strength: float) -> void:
	_pic(_tex(RAYS), at, height, Color(GOLD, clampf(strength, 0.0, 1.0) * 0.8), clock * 0.6)


func _burst(at: Vector2, t: float, reach: float) -> void:
	if t <= 0.0 or t >= 1.0:
		return
	_oval(at, Vector2.ONE * reach * (0.3 + 0.7 * t), Color(GOLD, 1.0 - t), 6.0 * (1.0 - t) + 1.0)
	for i: int in 8:
		var way := Vector2.from_angle(TAU * i / 8.0 + 0.3)
		draw_line(at + way * reach * (0.35 + 0.5 * t), at + way * reach * (0.55 + 0.6 * t), Color(Color.WHITE, 1.0 - t), 4.0, true)


func _number(text: String, at: Vector2, px: int, hue := GOLD) -> void:
	var font := get_theme_font("font", "Label")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var from := at + Vector2(-wide * 0.5, px * 0.36)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9, INK)
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, hue)


func _medal(number: int, at: Vector2, on := true) -> void:
	draw_circle(at, 17.0, GOLD if on else Color("5b6a92"), true, -1.0, true)
	draw_circle(at, 13.5, Color("23407c") if on else Color("2b3757"), true, -1.0, true)
	_number(str(number), at, 21, Color.WHITE)


## 손가락 끝: 누르면 물결
func _tap(at: Vector2, t: float) -> void:
	if t < -0.3 or t > 0.6:
		return
	var down := smoothstep(-0.3, 0.0, t)
	if t > 0.0:
		_oval(at, Vector2.ONE * (14.0 + 40.0 * t), Color(Color.WHITE, 0.9 - t * 1.5), 4.0)
	_pic(_tex(HAND), at + Vector2(22, 30) + Vector2(10, 16) * (1.0 - down), 62, Color(1, 1, 1, 1.0 - smoothstep(0.4, 0.6, t)), -0.4)


func _up(at: Vector2, side: float, alpha: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -side), at + Vector2(side * 0.9, 0), at + Vector2(side * 0.35, 0), at + Vector2(side * 0.35, side * 0.8),
			at + Vector2(-side * 0.35, side * 0.8), at + Vector2(-side * 0.35, 0), at + Vector2(-side * 0.9, 0)]), Color(Color("7df08a"), alpha))


func _arrow(from: Vector2, to: Vector2, hue: Color) -> void:
	var way := (to - from).normalized()
	var side := way.orthogonal() * 11.0
	draw_line(from, to - way * 14.0, hue, 7.0, true)
	draw_colored_polygon(PackedVector2Array([to, to - way * 20.0 + side, to - way * 20.0 - side]), hue)


## 0 → 1 로 튀어나오며 살짝 넘친다
static func _pop(t: float, from: float, sec := 0.35) -> float:
	var k := clampf((t - from) / sec, 0.0, 1.0)
	return 1.0 + 2.2 * pow(k - 1.0, 3.0) + 1.2 * pow(k - 1.0, 2.0) if k > 0.0 else 0.0


## 용사가 저절로 싸우고, 쓰러진 적이 금화를 떨어뜨리고, 뒤에 수호석이 있다
func _play_fight(t: float) -> void:
	_meadow()
	_pic(_tex(RAYS), Vector2(82, 118), 210, Color(Color("6ff0e0"), 0.35), t * 0.4)
	_stand(STONE, 82, 118)
	var step := 26.0 * sin(clampf(t / 1.2, 0.0, 1.0) * PI * 0.5)
	var hits: Array[float] = [1.5, 3.0]
	var near := minf(absf(t - hits[0]), absf(t - hits[1]))
	_hero_at(190 + step + (18.0 * (1.0 - smoothstep(0.0, 0.16, near))), 132, absf(sin(t * 8.0)) * 5.0 * (1.0 - smoothstep(0.9, 1.2, t)))
	for i: int in 2:
		var foe: String = ["slime", "goblin"][i]
		var born := float(i) * 1.4
		var gone := t - hits[i]
		if t < born:
			continue
		if gone < 0.0:
			_foe(foe, lerpf(560.0, 322.0, (t - born) / (hits[i] - born)), [74.0, 96.0][i])
		else:
			_burst(Vector2(316, GROUND - 48), gone / 0.45, 58)
			var fly := clampf(gone / 0.9, 0.0, 1.0)
			_pic(_tex(COIN), Vector2(lerpf(322, 466, fly), GROUND - 50 - sin(fly * PI) * 70 - fly * 78), 40, Color.WHITE)
	_pic(_tex(COIN), Vector2(466, 54), 40)
	var earned := int(t > hits[0] + 0.9) + int(t > hits[1] + 0.9)
	if earned > 0:
		_number("+%d" % earned, Vector2(466, 94), 29)


## 한 번 = 사거리, 또 한 번 = 짓기, 그다음 저절로 쏜다
func _play_build(t: float) -> void:
	_meadow()
	_road(GROUND + 4.0, 30.0)
	_hero_at(150, 104)
	var shown := smoothstep(0.7, 0.95, t)
	var built := _pop(t, 1.9)
	_oval(Vector2(250, GROUND - 6), Vector2(190, 46) * shown, Color(Color("7fe4ff"), 0.18 * shown))
	_oval(Vector2(250, GROUND - 6), Vector2(190, 46) * shown, Color(Color("7fe4ff"), 0.9 * shown), 3.0)
	if built > 0.0:
		_stand(SPRITE % "tower_arrow", 250, 150 * built)
		_burst(Vector2(250, GROUND - 60), (t - 1.9) / 0.5, 92)
	elif shown > 0.0:
		_stand(SPRITE % "tower_arrow", 250, 150, Color(0.7, 0.95, 1.0, 0.5 * shown))
	var shot := (t - 3.0) / 0.35
	if t > 2.3 and shot < 1.0:
		_foe("goblin", lerpf(560, 404, clampf((t - 2.3) / 1.0, 0.0, 1.0)), 84)
	if shot > 0.0 and shot < 1.0:
		_pic(_tex(SUPPLY % "arrow_dmg"), Vector2(270, 74).lerp(Vector2(404, GROUND - 44), shot), 46, Color.WHITE, 0.95)
	_burst(Vector2(404, GROUND - 44), (t - 3.35) / 0.45, 56)
	draw_rect(Rect2(20, 34, 82, 92), Color("23407c"))
	draw_rect(Rect2(20, 34, 82, 92), GOLD, false, 4.0)
	_pic(_tex(SPRITE % "tower_arrow"), Vector2(61, 80), 82)
	_tap(Vector2(72, 104), t - 0.7)
	_tap(Vector2(72, 104), t - 1.9)
	_medal(1, Vector2(330, 34), t >= 0.7)
	_medal(2, Vector2(374, 34), t >= 1.9)


## 세 장 가운데 하나
func _play_supply(t: float) -> void:
	var picked := smoothstep(1.5, 1.8, t)
	_rays(Vector2(260, 108), 330, picked)
	for i: int in 3:
		var art: String = ["arrow_dmg", "cannon_blast", "ice_slow"][i]
		var deal := _pop(t, 0.15 + i * 0.16)
		var mine := i == 1
		var rise := picked * (14.0 if mine else -10.0)
		var tint := Color.WHITE if mine else Color.WHITE.lerp(Color(0.45, 0.5, 0.65), picked)
		var grow := 1.0 + 0.16 * picked if mine else 1.0 - 0.08 * picked
		var at := Vector2(110 + i * 150, 112 - rise + (1.0 - deal) * 180)
		_pic(_tex(CARD_BACK), at, 178 * grow, tint)
		_oval(at, Vector2(49, 62) * grow, Color(Color("17305f"), tint.r))
		_pic(_tex(SUPPLY % art), at, 98 * grow, tint)
	_tap(Vector2(284, 146), t - 1.5)
	_burst(Vector2(260, 100), (t - 1.55) / 0.5, 130)


## 떼 · 단단한 적 · 빠른 적에게 맞는 타워
func _play_mix(t: float) -> void:
	var turn := int(t / 1.5)
	for i: int in 3:
		var x := 92.0 + i * 168.0
		var on := i == turn
		var tint := Color.WHITE if on else Color(0.62, 0.68, 0.82)
		draw_rect(Rect2(x - 78, 12, 156, 196), Color(Color("3d66ad"), 0.55 if on else 0.2))
		if on:
			draw_rect(Rect2(x - 78, 12, 156, 196), GOLD, false, 4.0)
		var hop := absf(sin(t * 6.0)) * 6.0 if on else 0.0
		for n: int in int(MATCHES[i][1]):
			_pic(_tex(SPRITE % MATCHES[i][0]), Vector2(x + (n - (int(MATCHES[i][1]) - 1) * 0.5) * 42.0, 54 - hop + absf(n - 1) * 5.0 * int(MATCHES[i][1] > 1)), 62, tint)
		_arrow(Vector2(x, 88), Vector2(x, 112), GOLD if on else Color(GOLD, 0.4))
		_pic(_tex(SPRITE % ("tower_" + str(MATCHES[i][2]))), Vector2(x, 160), 104 * (1.0 + 0.06 * hop / 6.0), tint)


## 코인 → +1 +2 +3 → 두 번째 기술
func _play_enhance(t: float) -> void:
	var level := int(t > 1.0) + int(t > 1.8) + int(t > 2.6)
	_rays(Vector2(236, 108), 300, 0.25 * level)
	for i: int in 3:
		var fly := clampf((t - 0.3 - i * 0.8) / 0.7, 0.0, 1.0)
		if fly < 1.0:
			_pic(_tex(COIN), Vector2(lerpf(54, 226, fly), 120 - sin(fly * PI) * 58 + (1.0 - fly) * 28), 54 - 16 * fly, Color.WHITE, fly * 3.0)
		_burst(Vector2(236, 110), (t - 1.0 - i * 0.8) / 0.4, 104)
	_hero_at(236, 158 + 4.0 * level)
	for i: int in 3:
		var at := Vector2(366 + i * 54, 176 - i * 40)
		var on := level > i
		var side := 50.0 * (_pop(t, 1.0 + i * 0.8) if on else 1.0)
		draw_rect(Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), Color("2f6fd0") if on else Color("26365f"))
		draw_rect(Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), GOLD if on else Color("5b6a92"), false, 3.0)
		_number("+%d" % (i + 1), at, 25, Color.WHITE if on else Color("8b99bd"))
	var second := _pop(t, 2.9, 0.4)
	if second > 0.0:
		_rays(Vector2(364, 66), 190, second)
		_pic(SkillArt.icon(str(GameDB.classes[_hero].get("skill2", ""))), Vector2(364, 66), 88 * second)


## 소환진 → 카드가 뒤집히며 새 용사
func _play_summon(t: float) -> void:
	var flash := smoothstep(1.0, 1.7, t)
	_pic(_tex(CIRCLE), Vector2(260, 110), 214, Color(Color("8fd0ff"), 0.85 - 0.45 * flash), t * 0.9)
	_rays(Vector2(260, 110), 380, flash)
	var others: Array = GameDB.classes.keys().filter(func(id: String) -> bool: return id != _hero and _tex(HERO_CARD % id) != null)
	for i: int in 3:
		var mid := i == 1
		var born := _pop(t, 0.2 if mid else 2.0 + i * 0.15)
		var spin := smoothstep(1.1, 1.75, t) if mid else 1.0
		var width := cos(spin * PI)
		var x := 260.0 + (i - 1) * 142.0
		var height := (188.0 if mid else 140.0) * born
		if width > 0.0:
			_pic(_tex(CARD_BACK), Vector2(x, 110), height, Color.WHITE, 0.0, maxf(width, 0.03))
		else:
			var tint := Color.WHITE if mid else Color(0.75, 0.8, 0.92)
			_card(_tex(HERO_CARD % others[i % others.size()]), Vector2(x, 110), height, maxf(-width, 0.03), tint)
	_burst(Vector2(260, 110), (t - 1.4) / 0.6, 150)


func _card(tex: Texture2D, at: Vector2, height: float, squeeze: float, tint: Color) -> void:
	if tex == null or height <= 0.0:
		return
	var whole := tex.get_size()
	var side := Vector2(height * 0.7, height)
	var part := Vector2(minf(whole.x, whole.y * 0.7), minf(whole.y, whole.x / 0.7))
	draw_set_transform_matrix(_base * Transform2D(0.0, Vector2(squeeze, 1.0), 0.0, at))
	draw_texture_rect_region(tex, Rect2(-side * 0.5, side), Rect2(Vector2((whole.x - part.x) * 0.5, 0.0), part), tint)
	draw_rect(Rect2(-side * 0.5, side), GOLD, false, 4.0)
	draw_set_transform_matrix(_base)


## 무기를 받아 들면 강해진다
func _play_weapon(t: float) -> void:
	_meadow()
	var fly := smoothstep(0.3, 1.2, t)
	_rays(Vector2(190, 100), 300, smoothstep(1.1, 1.4, t))
	_hero_at(180, 156)
	var tex := WeaponArt.of(_weapon)
	var at := Vector2(420, 84).lerp(Vector2(246, 108), fly) - Vector2(0, sin(fly * PI) * 40)
	_pic(tex, at, lerpf(136, 104, fly), Color.WHITE, (1.0 - fly) * -0.9 + sin(t * 3.0) * 0.05)
	_burst(Vector2(246, 108), (t - 1.2) / 0.5, 96)
	for i: int in 3:
		var rise := t - 1.5 - i * 0.28
		if rise > 0.0:
			_up(Vector2(352 + i * 50, 132 - minf(rise, 0.7) * 50 - i * 8), 25, 1.0 - smoothstep(1.7, 2.2, rise))


## 같은 기술 둘이 하나로
func _play_resonance(t: float) -> void:
	var close := smoothstep(1.2, 2.1, t)
	var one := _pop(t, 2.1, 0.45)
	_rays(Vector2(260, 104), 400, one)
	_hero_at(82, 146)
	_pic(WeaponArt.of(_weapon), Vector2(440, 108), 146, Color.WHITE, sin(t * 2.0) * 0.05)
	var medal := SkillArt.icon(_skill)
	if one <= 0.0:
		var beat := 1.0 + 0.06 * sin(t * 9.0)
		_oval(Vector2(lerpf(180, 260, close), 104), Vector2.ONE * 43 * beat, GOLD, 4.0)
		_oval(Vector2(lerpf(340, 260, close), 104), Vector2.ONE * 43 * beat, GOLD, 4.0)
		_pic(medal, Vector2(lerpf(180, 260, close), 104), 74 * beat)
		_pic(medal, Vector2(lerpf(340, 260, close), 104), 74 * beat)
		if close < 0.05:
			_number("=", Vector2(260, 104), 46)
	else:
		_pic(medal, Vector2(260, 104), 132 * one)
		for i: int in 2:
			_oval(Vector2(260 + (i * 2 - 1) * 9, 104), Vector2.ONE * 76 * one, GOLD, 5.0)
		_burst(Vector2(260, 104), (t - 2.1) / 0.6, 165)


## 받침 → 몸체 → 무기 → 룬
func _play_craft(t: float) -> void:
	_tower_parts(Vector2(330, 206), 176, t)
	var tower: String = GameDB.hero_towers.keys()[0]
	var parts := Profile.hero_parts(tower)
	for i: int in TowerArt.SLOTS.size():
		var at := Vector2(56 + (i % 2) * 92, 62 + (i >> 1) * 96)
		var used := t > 0.3 + i * 0.7
		draw_rect(Rect2(at - Vector2(40, 40), Vector2(80, 80)), Color("23407c") if used else Color("1a2a52"))
		draw_rect(Rect2(at - Vector2(40, 40), Vector2(80, 80)), GOLD if used else Color("5b6a92"), false, 3.0)
		_pic(TowerArt.texture(str(parts[TowerArt.SLOTS[i]]), TowerArt.SOUTH), at, 58, Color.WHITE if used else Color(0.7, 0.75, 0.88))
		_medal(i + 1, at + Vector2(-36, -34), used)
	_burst(Vector2(330, 110), (t - 3.0) / 0.6, 130)


## 부품이 아래부터 하나씩 떨어져 쌓인다 (foot = 바닥 가운데, height = 다 쌓은 높이)
func _tower_parts(foot: Vector2, height: float, t: float) -> void:
	var parts := Profile.hero_parts(GameDB.hero_towers.keys()[0])
	var lay := TowerArt.layout(parts)
	if lay.is_empty():
		return
	var k := height / TowerArt.total_height(parts)
	_rays(foot - Vector2(0, height * 0.5), height * 1.9, smoothstep(2.9, 3.3, t))
	_oval(foot, Vector2(height * 0.4, height * 0.1), Color(INK, 0.4))
	for i: int in TowerArt.SLOTS.size():
		var slot := TowerArt.SLOTS[i]
		var tex := TowerArt.texture(str(parts[slot]), TowerArt.SOUTH if slot == "weapon" else 0)
		var fall := clampf((t - 0.3 - i * 0.7) / 0.28, 0.0, 1.0)
		if tex == null or fall <= 0.0:
			continue
		var tall := tex.get_size().y * k
		var y := foot.y - float(lay[slot]) * k - (0.0 if slot == "rune" else tall * 0.5) - (1.0 - fall * fall) * 90.0
		_pic(tex, Vector2(foot.x + TowerArt.center_offset(str(parts[slot])) * k, y), tall, Color(1, 1, 1, fall))


## 수호석을 많이 지킬수록 별이 늘어난다
func _play_stars(t: float) -> void:
	var shares: Array = GameDB.bal("story.star_circle", [0.5, 0.9])
	for i: int in 3:
		var x := 92.0 + i * 168.0
		var on := t > 0.4 + i * 0.9
		var tint := Color.WHITE if on else Color(0.5, 0.56, 0.72)
		_pic(_tex(STONE), Vector2(x, 122), 92, tint)
		var share: float = [float(shares[0]) * 0.6, (float(shares[0]) + float(shares[1])) * 0.5, 1.0][i]
		draw_rect(Rect2(x - 58, 180, 116, 18), INK)
		draw_rect(Rect2(x - 55, 183, 110 * share, 12), Color("5fe3d2") if on else Color("3d6a7c"))
		for n: int in 3:
			var lit := on and n <= i
			_pic(_tex(STARS[int(lit)]), Vector2(x + (n - 1) * 44, 40 + absf(n - 1) * 7.0), 42 * (_pop(t, 0.4 + i * 0.9 + n * 0.12) if lit else 1.0))
	_burst(Vector2(428, 44), (t - 2.6) / 0.6, 90)


## 금빛 화살표가 가리키는 문 → 그 길목에 먼저
func _play_gate(t: float) -> void:
	_meadow()
	_road(GROUND - 6.0, 36.0)
	var beat := 0.5 + 0.5 * sin(t * 6.0)
	_pic(_tex(GATE), Vector2(470, 116), 136)
	_arrow(Vector2(428 - beat * 12, 42), Vector2(368 - beat * 12, 42), GOLD)
	_stand(SPRITE % "tower_arrow", 290, 150 * _pop(t, 0.6))
	if t > 1.3:
		for i: int in 2:
			_foe("slime", lerpf(580.0 + i * 70, 380.0 + i * 70, (t - 1.3) / 1.9), 60)
	_pic(_tex(STONE), Vector2(70, 122), 96)


func _play_special(t: float) -> void:
	_meadow()
	_stand(SPRITE % "tower_arrow", 104, 104)
	_arrow(Vector2(178, 126), Vector2(236, 126), GOLD)
	_tower_parts(Vector2(350, 204), 186, t * 1.6 + 0.3)


## 빙 돌며 피하면 공격은 저절로
func _play_hunted(t: float) -> void:
	_meadow()
	var mid := Vector2(260, 122)
	var turn := t / float(SCENES["hunted"]) * TAU
	_oval(mid, Vector2(170, 52), Color(Color.WHITE, 0.35), 4.0)
	var hero := mid + Vector2(cos(turn), sin(turn)) * Vector2(170, 52)
	var foe := mid + Vector2(cos(turn - 1.0), sin(turn - 1.0)) * Vector2(170, 52)
	var order: Array = [[hero, HeroLook.portrait(_hero), 108.0, -signf(sin(turn))], [foe, _tex(SPRITE % "goblin"), 84.0, -signf(sin(turn - 1.0))]]
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for one: Array in order:
		_oval(one[0] + Vector2(0, 26), Vector2(34, 8), Color(INK, 0.35))
		_pic(one[1], one[0] - Vector2(0, float(one[2]) * 0.5 - 26), one[2], Color.WHITE, 0.0, one[3])
	_burst(foe, fposmod(t, 0.9) / 0.4, 46)


## 칸이 차오르고 저절로 터진다
func _play_skill(t: float) -> void:
	var fill := clampf(t / 1.8, 0.0, 1.0)
	var medal := SkillArt.icon(str(GameDB.classes[_hero].get("skill1", "")))
	_rays(Vector2(360, 110), 330, smoothstep(1.8, 2.1, t))
	_hero_at(150, 158, sin(clampf((t - 1.8) / 0.4, 0.0, 1.0) * PI) * 16.0)
	_pic(medal, Vector2(360, 110), 120 * (1.0 + 0.25 * sin(clampf((t - 1.8) / 0.5, 0.0, 1.0) * PI)), Color(0.5, 0.55, 0.7).lerp(Color.WHITE, fill))
	draw_arc(Vector2(360, 110), 72, -PI * 0.5, -PI * 0.5 + TAU * maxf(fill, 0.01), 48, GOLD, 9.0, true)
	_burst(Vector2(360, 110), (t - 1.8) / 0.6, 150)
	_burst(Vector2(150, 116), (t - 1.9) / 0.6, 130)


## 보스가 닿기 전에 길에서
func _play_boss(t: float) -> void:
	_meadow()
	_road(GROUND - 6.0, 36.0)
	_pic(_tex(RAYS), Vector2(66, 118), 200, Color(Color("6ff0e0"), 0.35), t * 0.4)
	_pic(_tex(STONE), Vector2(66, 122), 104)
	var x := lerpf(520, 330, t / float(SCENES["boss"]))
	_foe("golem_boss", x, 160 + absf(sin(t * 4.0)) * 4.0)
	for i: int in 2:
		_stand(SPRITE % ["tower_cannon", "tower_laser"][i], 168 + i * 74, 118)
		var shot := fposmod(t + i * 0.45, 0.9) / 0.5
		_burst(Vector2(x - 40, 96 + i * 30), shot, 34)


## 시계가 5:00 을 채우고 수호석의 빛이 작은 마물을 쓸면, 남은 보스를 타워가 쓰러뜨린다
func _play_finish(t: float) -> void:
	_meadow()
	_road(GROUND - 6.0, 36.0)
	var lit := smoothstep(1.2, 1.9, t)
	_pic(_tex(RAYS), Vector2(66, 118), 200 + 520 * lit * (1.0 - smoothstep(1.9, 2.4, t)), Color(GOLD, 0.35 + 0.4 * lit), t * 0.4)
	_pic(_tex(STONE), Vector2(66, 122), 104)
	if t < 1.8:
		for i: int in 3:
			_foe("slime", 196.0 + i * 62.0 - t * 12.0, 58.0 * (1.0 - smoothstep(1.35 + i * 0.12, 1.6 + i * 0.12, t)))
	if t < 4.1:
		_foe("golem_boss", lerpf(470, 350, t / 4.1), 160 + absf(sin(t * 4.0)) * 4.0)
	for i: int in 2:
		_stand(SPRITE % ["tower_cannon", "tower_laser"][i], 168 + i * 74, 118)
		if t > 2.0:
			_burst(Vector2(lerpf(470, 350, t / 4.1) - 30, 96 + i * 30), fposmod(t + i * 0.45, 0.9) / 0.5, 34 if t < 4.0 else 90)
	var clock_font := get_theme_default_font()
	var now := mini(300, 294 + int(t * 5.0))
	var says := "%d:%02d" % [now / 60, now % 60]
	draw_string_outline(clock_font, Vector2(196, 44), says, HORIZONTAL_ALIGNMENT_CENTER, 128, 40, 10, INK)
	draw_string(clock_font, Vector2(196, 44), says, HORIZONTAL_ALIGNMENT_CENTER, 128, 40, GOLD if now == 300 else Color.WHITE)


## 숫자 키를 누르면 그 타워가 골라지고, 한 번 더 누르면 선다. Tab · Esc 도 한 번씩 눌린다
func _play_keys(t: float) -> void:
	_meadow()
	for i: int in 5:
		_key(str(i + 1), Vector2(76 + i * 62, 60), 50, i == 1 and (absf(t - 0.7) < 0.14 or absf(t - 1.5) < 0.14))
	_key("Tab", Vector2(408, 60), 84, absf(t - 2.6) < 0.16)
	_key("Esc", Vector2(484, 60), 60, absf(t - 3.4) < 0.16)
	if t > 0.7:
		_arrow(Vector2(138, 92), Vector2(138, 116), GOLD)
	_stand(SPRITE % ("tower_cannon"), 138, 96 * _pop(t, 1.5))
	_stand(SPRITE % "tower_laser", 408, 96 * _pop(t, 2.6))


func _key(says: String, at: Vector2, width: float, down: bool) -> void:
	var face := Rect2(at - Vector2(width, 48) * 0.5 + Vector2(0, 5.0 if down else 0.0), Vector2(width, 44))
	draw_style_box(UiTheme.box(Color("20304f"), Color(INK), 0, 0, 9), Rect2(at - Vector2(width, 48) * 0.5 + Vector2(0, 6), Vector2(width, 46)))
	draw_style_box(UiTheme.box(GOLD if down else Color("eef3ff"), Color("5d739e"), 2, 0, 9), face)
	var key_font := get_theme_default_font()
	draw_string(key_font, Vector2(face.position.x, face.get_center().y + 9), says, HORIZONTAL_ALIGNMENT_CENTER, width, 25, INK)


## 골렘 앞에서: 빨간 화살표의 화살은 튕기고, 초록 화살표의 캐논은 크게 들어간다
func _play_match(t: float) -> void:
	_meadow()
	var good := t > 2.4
	var beat := fmod(t, 2.4)
	var fly := clampf((beat - 0.7) / 0.35, 0.0, 1.0)
	var hit := clampf((beat - 1.05) / 0.9, 0.0, 1.0)
	_foe("golem_boss", 400.0 + (10.0 * sin(hit * 30.0) * (1.0 - hit) if good and hit > 0.0 else 0.0), 172)
	_stand(SPRITE % ("tower_cannon" if good else "tower_arrow"), 116, 128 * _pop(beat, 0.0))
	SLOT.draw_edge(self, Vector2(186, 60 + sin(t * 6.0) * 3.0), good, 2.2)
	if fly > 0.0 and fly < 1.0:
		var at := Vector2(lerpf(150, 350, fly), 104.0 - sin(fly * PI) * (40.0 if good else 14.0))
		if good:
			draw_circle(at, 12.0, INK)
		else:
			draw_line(at - Vector2(20, 0), at + Vector2(12, 0), Color("f3e2b8"), 5.0, true)
	if hit > 0.0:
		_burst(Vector2(352, 104), hit, 120 if good else 40)
		var px := 58 if good else 32
		draw_string_outline(get_theme_default_font(), Vector2(300, 74 - 26.0 * hit), "39" if good else "3", HORIZONTAL_ALIGNMENT_CENTER, 90, px, 10, INK)
		draw_string(get_theme_default_font(), Vector2(300, 74 - 26.0 * hit), "39" if good else "3", HORIZONTAL_ALIGNMENT_CENTER, 90, px, Color("ffe45c") if good else Color("aab2c4"))


## 수호석 둘레의 고리가 하나씩 켜지고, 다섯이 차면 보스가 온다
func _play_endless(t: float) -> void:
	_meadow()
	var at := Vector2(150, 118)
	for i: int in 5:
		var on := _pop(t, 0.4 + i * 0.6)
		draw_arc(at, 58.0 + i * 9.0, 0.0, TAU, 48, Color(INK, 0.45), 5.0, true)
		if on > 0.0:
			draw_arc(at, 58.0 + i * 9.0, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, on), 48, Color("6ff0e0").lerp(GOLD, i / 4.0), 5.0, true)
	_pic(_tex(STONE), at, 92)
	for i: int in 2 + int(minf(t, 2.9)):
		_foe("goblin", 300.0 + i * 46.0 + 4.0 * sin(t * 5.0 + i), 62)
	if t > 3.0:
		_foe("golem_boss", lerpf(560, 430, smoothstep(3.0, 4.6, t)), 168)


## 반 친구들이 모이고, 가운데 도장이 찍히고, 색종이가 날린다
func _play_graduate(t: float) -> void:
	var stamped := _pop(t, 1.3, 0.3)
	_rays(Vector2(260, 92), 420, smoothstep(1.3, 1.7, t))
	var team: Array[String] = [_hero]
	for id: String in ["swordsman", "mage", "knight", "druid", "frost_witch", "pyromancer"]:
		if id != _hero and team.size() < 5:
			team.append(id)
	for i: int in team.size():
		var side := 0 if i == 0 else (1 if i % 2 == 1 else -1) * ((i + 1) >> 1)
		var come := _pop(t, 0.15 + absf(side) * 0.16)
		var hop := absf(sin(t * 5.0 + i * 1.3)) * 12.0 * smoothstep(1.4, 1.7, t)
		var height := (138.0 if i == 0 else 112.0 - absf(side) * 6.0) * come
		_oval(Vector2(260 + side * 98, 206), Vector2(height * 0.3, height * 0.07), Color(INK, 0.4))
		_pic(HeroLook.portrait(team[i]), Vector2(260 + side * 98, 206 - height * 0.5 - hop), height)
	_pic(_tex(SEAL), Vector2(260, 46), 82 * stamped * (1.0 + 0.8 * (1.0 - smoothstep(1.3, 1.5, t))))
	_burst(Vector2(260, 46), (t - 1.45) / 0.6, 130)
	if t > 1.5:
		for i: int in 26:
			var fall := fposmod((t - 1.5) * (0.42 + 0.04 * (i % 5)) + i * 0.137, 1.0)
			var at := Vector2(fposmod(i * 97.0, 520.0) + sin(t * 3.0 + i) * 12.0, fall * 230.0 - 10.0)
			_pic(_tex("res://art/gacha/spark_star.png"), at, 26, [GOLD, Color("7fe4ff"), Color("ff9fb8"), Color("9ff0a8")][i % 4], t * 2.0 + i)
