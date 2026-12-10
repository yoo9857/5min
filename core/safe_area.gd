## 노치·홈 바를 피한 안전 영역 여백 (게임 내용을 모른다).
## 반환: 화면(캔버스) 좌표 기준 위·아래·왼쪽·오른쪽 여백. 데스크톱·편집기에서는 0.
class_name SafeArea
extends RefCounted


static func margins(viewport: Viewport) -> Dictionary:
	var out := { "top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0 }
	if viewport == null or not OS.has_feature("mobile"):
		return out
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var canvas := viewport.get_visible_rect().size
	if screen.x <= 0.0 or screen.y <= 0.0 or safe.size.x <= 0.0:
		return out
	var k := canvas / screen
	out["top"] = maxf(0.0, safe.position.y * k.y)
	out["left"] = maxf(0.0, safe.position.x * k.x)
	out["bottom"] = maxf(0.0, (screen.y - safe.end.y) * k.y)
	out["right"] = maxf(0.0, (screen.x - safe.end.x) * k.x)
	return out
