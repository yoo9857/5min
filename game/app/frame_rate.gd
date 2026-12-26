## 화면 프레임 고르기 (설정 fps). auto = 60 을 노리고, 전투에서 못 지키면 RenderScale 이 40(120Hz 화면) · 30 으로 고정해
## 프레임 간격을 고르게 한다 (60 과 40 이 섞이면 평균이 높아도 더 끊겨 보인다). 숫자를 고르면 그 프레임으로 고정 (30 = 배터리 아끼기).
## 90 · 120 은 화면 주사율이 그만큼 되어야 보인다. 전투의 움직임은 그때만 틱 사이를 잇는다 (Glide)
class_name FrameRate
extends RefCounted

const AUTO := "auto"
const CHOICES: Array[String] = ["auto", "30", "40", "60", "90", "120"]
const SMOOTH := 60
const SAVER := 30
const MOST := 120
## 설정 graphics (RenderScale 이 전투에서 읽는다): 기기에 맞춤 · 늘 가장 선명하게 (느려도 낮추지 않는다) · 늘 가벼운 화면 (열 · 배터리, 느린 PC)
const SHARP := "high"
const PLAIN := "light"
const GRADES: Array[String] = [AUTO, SHARP, PLAIN]


## 고른 값의 프레임 상한 (자동은 60 — 전투에서는 RenderScale 이 기기에 맞춰 낮출 수 있다)
static func cap(choice: String) -> int:
	return SMOOTH if choice == AUTO else clampi(choice.to_int(), SAVER, MOST)


## 예전 세이브: 켜고 끄던 smooth_fps(60 · 30)를 고르기로 (켜짐 = 자동, 꺼짐 = 30). 모르는 값은 자동으로
static func carry_old(settings: Dictionary) -> void:
	if settings.has("smooth_fps"):
		if str(settings.get("fps", AUTO)) == AUTO:
			settings["fps"] = AUTO if bool(settings["smooth_fps"]) else str(SAVER)
		settings.erase("smooth_fps")
	if not (str(settings.get("fps", AUTO)) in CHOICES):
		settings["fps"] = AUTO


## 고른 프레임을 이 화면이 다 보여 주나. 아니면 보여 줄 수 있는 주사율, 다 보여 주거나 알 수 없으면 0
static func short_of(choice: String) -> int:
	var screen := roundi(DisplayServer.screen_get_refresh_rate())
	return screen if screen > 0 and choice != AUTO and cap(choice) > screen + 1 else 0
