## 조합 완성 연출 (타워 탭 위에 겹쳐 그린다): 진열대의 탑에서 빛살 · 충격 고리 · 불꽃이 터지고,
## 화면을 가로지르는 띠가 옆에서 밀려 들어온 뒤 조합 이름이 크게 "쾅" 찍힌다 (흰 번쩍임 · 흔들림) → 잠깐 머물다 사라진다.
## play(작은 제목, 조합 이름, 탑 자리) 로 시작. 순서는 시간(_t)으로만 정한다. 걸리는 시간 · 크기는 balance.json fx_combo.
class_name ComboFx
extends Control

const BAND := Color(0.05, 0.04, 0.12, 0.9)
const GOLD := Color(1.0, 0.82, 0.32)
const HOT := Color(1.0, 0.96, 0.8)
const EMBER := Color(1.0, 0.55, 0.22)
const INK := Color(0.07, 0.06, 0.16)
const RAYS := 14
const RINGS := 3
const SLAM_FROM := 2.6
const SLAM_OVER := 1.12

var _t := -1.0
var _title := ""
var _name := ""
var _origin := Vector2.ZERO
var _sparks: Array[Dictionary] = []
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cfg = GameDB.bal("fx_combo", {})


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


## 연출을 시작한다. origin = 탑이 서 있는 자리 (이 컨트롤 좌표)
func play(title: String, combo: String, origin: Vector2) -> void:
	_title = title
	_name = combo
	_origin = origin
	_t = 0.0
	_sparks.clear()
	_rng.randomize()
	for i: int in int(_n("sparks")):
		var dir := Vector2.RIGHT.rotated(_rng.randf() * TAU)
		_sparks.append({ "at": origin, "vel": dir * _rng.randf_range(0.35, 1.0) * _n("spark_speed") + Vector2(0, -_n("spark_lift")),
				"size": _rng.randf_range(0.5, 1.0) * _n("spark_size"), "hot": _rng.randf() < 0.4 })
	Sfx.play("supply")
	queue_redraw()


func is_playing() -> bool:
	return _t >= 0.0


## 연출 전체 길이 (초)
func length() -> float:
	return _n("wipe_sec") + _n("slam_sec") + _n("hold_sec") + _n("fade_sec")


## 지금 띠 위의 조합 이름 글자 배율 (테스트 · 검증용: 크게 시작해 1 로)
func name_scale() -> float:
	var k := clampf((_t - _n("wipe_sec")) / maxf(0.001, _n("slam_sec")), 0.0, 1.0)
	if k < 0.7:
		return lerpf(SLAM_FROM, SLAM_OVER, k / 0.7)
	return lerpf(SLAM_OVER, 1.0, (k - 0.7) / 0.3)


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	for spark: Dictionary in _sparks:
		spark["vel"] = Vector2(spark["vel"]) + Vector2(0, _n("spark_gravity")) * delta
		spark["at"] = Vector2(spark["at"]) + Vector2(spark["vel"]) * delta
	if _t >= length():
		_t = -1.0
		_sparks.clear()
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var total := length()
	var fade := clampf((total - _t) / maxf(0.001, _n("fade_sec")), 0.0, 1.0)
	_draw_burst(fade)
	_draw_band(fade)


## 탑에서 터지는 것: 돌아가는 빛살 · 퍼지는 고리 · 불꽃
func _draw_burst(fade: float) -> void:
	var grow := clampf(_t / maxf(0.001, _n("burst_sec")), 0.0, 1.0)
	var reach := _n("ray_reach") * (0.4 + 0.6 * grow)
	var spin := _t * _n("ray_spin")
	for i: int in RAYS:
		var angle := TAU * i / RAYS + spin
		var half := TAU / RAYS * 0.22
		var shape := PackedVector2Array([_origin, _origin + Vector2.RIGHT.rotated(angle - half) * reach, _origin + Vector2.RIGHT.rotated(angle + half) * reach])
		draw_colored_polygon(shape, Color(GOLD, 0.2 * fade * (1.0 - 0.5 * grow)))
	for i: int in RINGS:
		var k := clampf((_t - i * 0.12) / maxf(0.001, _n("burst_sec")), 0.0, 1.0)
		if k > 0.0 and k < 1.0:
			draw_arc(_origin, _n("ring_reach") * k, 0.0, TAU, 56, Color(HOT, (1.0 - k) * fade), 10.0 * (1.0 - k) + 2.0, true)
	draw_circle(_origin, _n("ring_reach") * 0.35 * (1.0 - grow), Color(HOT, 0.75 * (1.0 - grow)))
	for spark: Dictionary in _sparks:
		var side := float(spark["size"]) * (0.4 + 0.6 * fade)
		var at := Vector2(spark["at"])
		var color := Color(HOT if bool(spark["hot"]) else EMBER, fade)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -side), at + Vector2(side * 0.6, 0), at + Vector2(0, side), at + Vector2(-side * 0.6, 0)]), color)


## 화면을 가로지르는 띠 + 조합 이름: 띠가 왼쪽에서 밀려 들어오고 → 이름이 크게 찍히며 번쩍 · 흔들림 → 머무름 → 사라짐
func _draw_band(fade: float) -> void:
	var font := get_theme_default_font()
	var wipe := clampf(_t / maxf(0.001, _n("wipe_sec")), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - wipe, 3.0)
	var height := _n("band_height")
	var mid := size.y * _n("band_at")
	var since_slam := _t - _n("wipe_sec") - _n("slam_sec") * 0.7
	var shake := Vector2.ZERO
	if since_slam > 0.0 and since_slam < _n("shake_sec"):
		var k := 1.0 - since_slam / _n("shake_sec")
		shake = Vector2(sin(since_slam * 90.0), cos(since_slam * 70.0)) * _n("shake_px") * k
	var band := Rect2(shake.x, mid - height * 0.5 + shake.y, size.x * eased, height)
	draw_rect(band, Color(BAND, BAND.a * fade))
	for edge: float in [band.position.y, band.end.y - 4.0]:
		draw_rect(Rect2(band.position.x, edge, band.size.x, 4.0), Color(GOLD, fade))
	draw_rect(Rect2(band.position.x, band.position.y + 8.0, band.size.x, 2.0), Color(GOLD, 0.45 * fade))
	draw_rect(Rect2(band.position.x, band.end.y - 10.0, band.size.x, 2.0), Color(GOLD, 0.45 * fade))
	if wipe < 1.0:
		return
	var centre := Vector2(size.x * 0.5, mid) + shake
	var title_size := int(_n("title_font"))
	var title_w := font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var title_at := centre + Vector2(-title_w * 0.5, -height * 0.5 + title_size + 12.0)
	draw_string_outline(font, title_at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, 6, Color(INK, fade))
	draw_string(font, title_at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color(HOT, fade))
	var name_size := int(_n("name_font"))
	var room := size.x * 0.92
	var need := font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	if need > room:
		name_size = int(name_size * room / need)
		need = font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	var grow := name_scale()
	draw_set_transform(centre + Vector2(0, height * 0.2), 0.0, Vector2(grow, grow))
	var at := Vector2(-need * 0.5, name_size * 0.34)
	draw_string_outline(font, at, _name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, 12, Color(INK, fade))
	draw_string(font, at, _name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Color(GOLD, fade))
	draw_set_transform(Vector2.ZERO)
	if since_slam > 0.0 and since_slam < _n("flash_sec"):
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5 * (1.0 - since_slam / _n("flash_sec"))))
