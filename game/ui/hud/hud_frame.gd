## 전투 HUD 의 화면 틀 (상태 없는 도우미 + 자리 되돌리기).
## 가로 화면의 논리 높이는 세로 때와 같은 1280 이라, 폰을 눕히면 세로용 단추와 글자가 실제로는 절반 크기(56%)로 보인다.
## → 가로에서는 HUD 뿌리를 통째로 키워(zoom) 그린다. 조각들은 세로와 같은 치수(단추 64 · 글자 22)를 그대로 쓰고 자리만 가로용으로 짠다.
## 키워 그린 글자가 흐려지지 않게, 그 배율로 또렷하게 뽑은 글꼴(sharp_theme)을 HUD 에만 입힌다.
extends RefCounted

## 가로 화면에서 HUD 가 차지할 최소 논리 폭: 이보다 좁은 화면(4:3 태블릿)은 덜 키운다
const ROOM := 1450.0
const ZOOM_MOST := 1.5
const ZOOM_LEAST := 1.2
const PLACE: Array[String] = ["anchor_left", "anchor_top", "anchor_right", "anchor_bottom", "grow_horizontal", "grow_vertical",
		"offset_left", "offset_top", "offset_right", "offset_bottom", "custom_minimum_size"]

static var _source: Theme
static var _sharp: Theme
## 원래 글꼴 파일 → 또렷하게 뽑는 사본 (전투마다 다시 만들지 않는다)
static var _faces := {}

## 컨트롤 → 세로 화면에서의 자리 (PLACE 순서)
var _tall := {}


## HUD 를 몇 배로 키워 그리나: 세로 1, 가로 1.2 ~ 1.5
static func zoom(view: Vector2) -> float:
	return 1.0 if view.x <= view.y else clampf(view.x / ROOM, ZOOM_LEAST, ZOOM_MOST)


static func zoom_of(node: Node) -> float:
	return zoom(node.get_viewport().get_visible_rect().size)


## 화면 좌표(터치 · unproject) → 그 컨트롤 안의 좌표 (HUD 가 커져 있어도 맞게)
static func local(ctrl: Control, at: Vector2) -> Vector2:
	return ctrl.get_global_transform().affine_inverse() * at


## 가로 HUD 의 테마: base 와 같고 글꼴만 raster 배로 또렷하게 뽑는다 (화면 배율 × zoom)
static func sharp_theme(base: Theme, raster: float) -> Theme:
	if _source != base:
		_source = base
		_sharp = base.duplicate() as Theme
		var made := base.default_font as FontVariation
		if made != null:
			var font := made.duplicate() as FontVariation
			font.base_font = _copy(made.base_font)
			var chain: Array[Font] = []
			for spare: Font in made.fallbacks:
				chain.append(_copy(spare))
			font.fallbacks = chain
			_sharp.default_font = font
	for face: FontFile in _faces.values():
		if not is_equal_approx(face.oversampling, raster):
			face.oversampling = raster
	return _sharp


static func _copy(font: Font) -> Font:
	if not font is FontFile:
		return font
	if not _faces.has(font):
		_faces[font] = font.duplicate()
	return _faces[font]


## 가로로 옮기기 전에 세로 자리를 적어 둔다 (이미 적었으면 그대로)
func keep(ctrl: Control) -> void:
	if not _tall.has(ctrl):
		_tall[ctrl] = PLACE.map(func(key: String) -> Variant: return ctrl.get(key))


## 적어 둔 컨트롤을 모두 세로 자리로 되돌린다
func restore() -> void:
	for ctrl: Control in _tall:
		var at: Array = _tall[ctrl]
		for i: int in PLACE.size():
			ctrl.set(PLACE[i], at[i])
	_tall.clear()


## 부모의 왼쪽 위에서 잰 네모에 놓는다
func put(ctrl: Control, area: Rect2) -> void:
	keep(ctrl)
	ctrl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ctrl.offset_left = area.position.x
	ctrl.offset_top = area.position.y
	ctrl.offset_right = area.end.x
	ctrl.offset_bottom = area.end.y
