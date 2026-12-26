## 화면 방향: 설정 「가로 화면」(Profile 설정 landscape)을 기기에 적용하고, 지금 화면이 가로인지 알려 준다.
## 폰 = 화면 방향을 가로(센서) / 세로로 고정, PC(스팀) = 창 크기를 16:9 / 9:16 으로. 기준 해상도(720×1280, expand)는 그대로라
## 가로에서도 논리 높이가 1280 이어서 세로용 UI 수치가 그대로 맞는다. 배치를 나누는 쪽은 landscape() 로 실제 모양을 본다.
class_name ScreenMode
extends RefCounted

## 다음에 켤 때 엔진이 창을 만들면서 바로 읽는 파일 (project.godot 의 config/project_settings_override). 게임 코드는 데이터를 다 읽은 뒤에야
## 돌아서, 이 파일이 없으면 그동안(PC 약 6초) 기본 방향의 창에 시작 그림이 떠 있다가 돌아간다
const START := "user://screen.cfg"
const Picture := preload("res://game/app/start_picture.gd")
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
	Router.window_filled.connect(func(on: bool) -> void:
		Profile.set_setting("fullscreen", on)
		fill(on))
	fill(bool(Profile.setting("fullscreen")))


## PC: 전체 화면 ↔ 창 (설정 「전체 화면」, F11 · Alt+Enter). 창으로 돌아오면 고른 방향의 크기로
static func fill(on: bool) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_feature("pc") or filled() == on:
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	_applied = -1
	apply(bool(Profile.setting("landscape")))


static func filled() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## 다른 창으로 가면 전투를 멈추나 (PC. 폰은 앱이 뒤로 가면 늘 멈춘다). 테스트 · 증거 도구는 멈추지 않는다
static func stops_away() -> bool:
	return OS.has_feature("pc") and Legal.live() and bool(Profile.setting("auto_pause"))


## 설정을 기기에 적용한다. 같은 값이면 아무것도 하지 않는다 (소리 크기를 바꿀 때마다 창이 움직이지 않게)
static func apply(want_landscape: bool) -> void:
	var mode := 1 if want_landscape else 0
	if mode == _applied or DisplayServer.get_name() == "headless":
		return
	_applied = mode
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(_turned(want_landscape))
		_remember(phone_file(want_landscape))
		return
	var key := "screen.pc_landscape" if want_landscape else "screen.pc_portrait"
	var fallback: Array = [1280, 720] if want_landscape else [450, 800]
	var wh: Array = GameDB.bal(key, fallback)
	var want := Vector2i(int(wh[0]), int(wh[1]))
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var fit := minf(1.0, minf(usable.size.x * 0.9 / want.x, usable.size.y * 0.9 / want.y))
	want = Vector2i(roundi(want.x * fit), roundi(want.y * fit))
	_remember(start_file(want))
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var now := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	if now.size == want and usable.encloses(now):
		return
	DisplayServer.window_set_size(want)
	DisplayServer.window_set_position(usable.position + (usable.size - want) / 2)


## 화면이 설정한 방향으로 돌아왔나. 폰은 돌아가는 데 잠깐 걸려, 그 전에 첫 화면을 그리면 세로로 보였다가 가로로 바뀐다. PC 창은 바로 바뀐다
static func settled(node: Node) -> bool:
	return not OS.has_feature("mobile") or landscape(node) == (_applied == 1)


static func _turned(want_landscape: bool) -> DisplayServer.ScreenOrientation:
	return DisplayServer.SCREEN_SENSOR_LANDSCAPE if want_landscape else DisplayServer.SCREEN_PORTRAIT


## 폰의 시작 파일: 켜는 순간부터 그 방향으로 열리고 그림도 그 모양이다
static func phone_file(want_landscape: bool) -> ConfigFile:
	var file := ConfigFile.new()
	file.set_value("display", "window/handheld/orientation", _turned(want_landscape))
	file.set_value("application", "boot_splash/image.mobile", Picture.WIDE if want_landscape else Picture.TALL)
	return file


## PC 의 시작 파일: 창 크기와 그 모양에 맞는 시작 그림. 내보낸 빌드의 기본값(.template)도 함께 덮는다. 편집기 실행의 그림은 start_picture.gd 가 띄운다
static func start_file(window: Vector2i) -> ConfigFile:
	var file := ConfigFile.new()
	for build: String in ["", ".template"]:
		file.set_value("display", "window/size/window_width_override" + build, window.x)
		file.set_value("display", "window/size/window_height_override" + build, window.y)
		file.set_value("display", "window/size/mode" + build, DisplayServer.WINDOW_MODE_FULLSCREEN if bool(Profile.setting("fullscreen")) else DisplayServer.WINDOW_MODE_WINDOWED)
	file.set_value("application", "boot_splash/image.template", Picture.path_for(window))
	return file


## 임시 저장으로 도는 테스트 · 촬영 도구는 남기지 않는다 (다음에 켜는 진짜 게임의 창이 바뀐다)
static func _remember(file: ConfigFile) -> void:
	if Profile.store.path != Profile.PATH:
		return
	if FileAccess.get_file_as_string(START) != file.encode_to_text():
		file.save(START)


## 전투 카메라: 세로 = 화면 너비에 시야를 맞춤 (원래 방식), 가로 = 높이에 맞춤 (안 그러면 위아래가 잘려 땅이 거의 안 보이고 용사가 너무 커진다).
## 가로는 화면이 넓어 시야각을 그대로 두면 가장자리가 늘어져 보인다(원근 왜곡) → 시야각을 좁히고(망원) 그만큼 멀리서 본다.
## 반환 = 카메라 거리 배율 (보이는 넓이 = camera.landscape_frame 도 시야각일 때와 같게). 세로는 1
static func fit_camera(cam: Camera3D, portrait_fov: float, raid := false) -> float:
	if not landscape(cam):
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.fov = portrait_fov
		return 1.0
	var lens := float(GameDB.bal("camera.landscape_fov", 30.0))
	var frame := float(GameDB.bal("camera.landscape_raid_frame" if raid else "camera.landscape_frame", 60.0))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = lens
	return tan(deg_to_rad(frame) * 0.5) / tan(deg_to_rad(lens) * 0.5)


## 카드 격자 열 수 (node = 격자를 담은 스크롤): 세로 화면은 기본 열(base) 그대로, 가로 화면에서 카드가 가로 aspect : 세로 1 쯤이 되도록 열을 늘린다
## (안 늘리면 카드가 길쭉한 띠가 되어 그림이 눈만 보인다). 칸 사이 8
static func grid_columns(node: Control, card_height: float, base: int, aspect: float, most: int) -> int:
	if not landscape(node):
		return base
	var width := node.size.x
	return maxi(base, mini(most, roundi((width + 8.0) / (card_height * aspect + 8.0))))

