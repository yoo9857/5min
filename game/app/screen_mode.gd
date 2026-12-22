## 화면 방향: 설정 「가로 화면」(Profile 설정 landscape)을 기기에 적용하고, 지금 화면이 가로인지 알려 준다.
## 폰 = 화면 방향을 가로(센서) / 세로로 고정, PC(스팀) = 창 크기를 16:9 / 9:16 으로. 기준 해상도(720×1280, expand)는 그대로라
## 가로에서도 논리 높이가 1280 이어서 세로용 UI 수치가 그대로 맞는다. 배치를 나누는 쪽은 landscape() 로 실제 모양을 본다.
class_name ScreenMode
extends RefCounted

static var _applied := -1


## 지금 화면(뷰포트)이 가로로 넓은가 — 설정이 아니라 실제 모양 (창을 끌어 늘린 PC 도 맞게)
static func landscape(node: Node) -> bool:
	var size := node.get_viewport().get_visible_rect().size
	return size.x > size.y


## 게임을 켤 때 (Boot): 처음 켠 내보낸 PC 빌드(스팀)는 가로로 시작한다 — 폰 · 편집기 · 테스트는 세로 그대로. 그 뒤로는 설정을 따른다
static func first_launch() -> void:
	if not bool(Profile.setting("screen_picked")):
		Profile.set_setting("screen_picked", true)
		if OS.has_feature("pc") and not OS.has_feature("editor"):
			Profile.set_setting("landscape", true)
	apply(bool(Profile.setting("landscape")))


## 설정을 기기에 적용한다. 같은 값이면 아무것도 하지 않는다 (소리 크기를 바꿀 때마다 창이 움직이지 않게)
static func apply(want_landscape: bool) -> void:
	var mode := 1 if want_landscape else 0
	if mode == _applied or DisplayServer.get_name() == "headless":
		return
	_applied = mode
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE if want_landscape else DisplayServer.SCREEN_PORTRAIT)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var key := "screen.pc_landscape" if want_landscape else "screen.pc_portrait"
	var fallback: Array = [1280, 720] if want_landscape else [450, 800]
	var wh: Array = GameDB.bal(key, fallback)
	var want := Vector2i(int(wh[0]), int(wh[1]))
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var fit := minf(1.0, minf(usable.size.x * 0.9 / want.x, usable.size.y * 0.9 / want.y))
	want = Vector2i(roundi(want.x * fit), roundi(want.y * fit))
	DisplayServer.window_set_size(want)
	DisplayServer.window_set_position(usable.position + (usable.size - want) / 2)


## 전투 카메라: 세로 = 화면 너비에 시야를 맞춤 (원래 방식), 가로 = 높이에 맞춤 (안 그러면 위아래가 잘려 땅이 거의 안 보이고 용사가 너무 커진다).
## 가로는 화면이 넓어 시야각을 그대로 두면 가장자리가 늘어져 보인다(원근 왜곡) → 시야각을 좁히고(망원) 그만큼 멀리서 본다.
## 반환 = 카메라 거리 배율 (보이는 넓이 = camera.landscape_frame 도 시야각일 때와 같게). 세로는 1
static func fit_camera(cam: Camera3D, portrait_fov: float) -> float:
	if not landscape(cam):
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = portrait_fov
		return 1.0
	var lens := float(GameDB.bal("camera.landscape_fov", 30.0))
	var frame := float(GameDB.bal("camera.landscape_frame", 46.0))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = lens
	return tan(deg_to_rad(frame) * 0.5) / tan(deg_to_rad(lens) * 0.5)


## 가로 화면에서 가로로 꽉 차던 줄(타워 판 · 체력 막대)을 가운데 띠(화면 너비의 half × 2)로 모은다. 여백(offset)은 그대로 둔다
static func band(ctrl: Control, wide: bool, half: float) -> void:
	ctrl.anchor_left = 0.5 - half if wide else 0.0
	ctrl.anchor_right = 0.5 + half if wide else 1.0


## 카드 격자 열 수 (node = 격자를 담은 스크롤): 세로 화면은 기본 열(base) 그대로, 가로 화면에서 카드가 가로 aspect : 세로 1 쯤이 되도록 열을 늘린다
## (안 늘리면 카드가 길쭉한 띠가 되어 그림이 눈만 보인다). 칸 사이 8
static func grid_columns(node: Control, card_height: float, base: int, aspect: float, most: int) -> int:
	if not landscape(node):
		return base
	var width := node.size.x
	return maxi(base, mini(most, roundi((width + 8.0) / (card_height * aspect + 8.0))))

