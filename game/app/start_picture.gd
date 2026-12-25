## 켜는 순간의 그림 (autoload StartPicture, 가장 먼저 만들어진다): 별자리의 첫 장면을 실제 창 모양에 맞춰 화면 가득 보여 준다.
## 엔진은 게임 코드보다 먼저 그림을 하나 띄우는데, 그때는 저장해 둔 방향(ScreenMode 의 user://screen.cfg)만 알고 창의 실제 모양은 모른다.
## 파일이 없거나 창 크기만 따로 준 실행(PC 창 1920×1080, 가로로 들고 켠 폰)에서 세로 그림이 가운데에 떠 있던 것을 여기서 바로잡는다.
## 그림이 넉넉히 넓고 길어(21:9 · 9:21) 창을 가득 덮게 하면 가로는 높이에, 세로는 폭에 맞는다. 움직이는 별자리(arrival_vault.gd sky)의 크기 규칙과 같아서 이어질 때 튀지 않는다.
extends Node

const TALL := "res://art/app/launch/dawn_tall.png"
const WIDE := "res://art/app/launch/dawn_wide.png"
## 별자리의 지름은 폭과 높이 × 이 값 가운데 작은 쪽을 따른다 (arrival_vault.gd)
const TURN := 0.75


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := DisplayServer.window_get_size()
	if not _already_up(window):
		cover(window)


## 창을 그 모양의 그림으로 덮는다 (첫 장면이 그려지기 전에만)
static func cover(window: Vector2i) -> void:
	if DisplayServer.get_name() == "headless" or window.x <= 0 or window.y <= 0:
		return
	var image := load_image(path_for(window))
	if image != null:
		RenderingServer.set_boot_image_with_stretch(image, ProjectSettings.get_setting("application/boot_splash/bg_color"),
				RenderingServer.SPLASH_STRETCH_MODE_COVER)


static func is_wide(window: Vector2) -> bool:
	return window.x > window.y * TURN


static func path_for(window: Vector2) -> String:
	return WIDE if is_wide(window) else TALL


## 그림은 「keep」 으로 가져온 원본 PNG 다 (엔진이 시작할 때 읽는 형식). 내보낸 빌드에서도 읽히게 파일로 연다
static func load_image(path: String) -> Image:
	var image := Image.new()
	return image if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK else null


## 엔진이 이미 맞는 그림을 띄웠으면 다시 그리지 않는다
static func _already_up(window: Vector2) -> bool:
	return bool(ProjectSettings.get_setting_with_override("application/boot_splash/show_image")) \
			and str(ProjectSettings.get_setting_with_override("application/boot_splash/image")) == path_for(window)
