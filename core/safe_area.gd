## 노치·홈 바를 피한 안전 영역 여백 (게임 내용을 모른다).
## 반환: 화면(캔버스) 좌표 기준 위·아래·왼쪽·오른쪽 여백. 데스크톱·편집기에서는 0.
class_name SafeArea
extends RefCounted

## 테스트 · 증거 도구가 폰인 척할 때: 짧은 쪽 폭과 여백(포인트) { short, top, bottom, side, wide_bottom }. 비면 진짜 기기 값
static var pretend: Dictionary = {}


## 가로로 든 폰의 아래 홈 막대 자리 가운데 비워 두는 몫. 막대는 저절로 숨고 첫 밀기는 게임이 받으므로(iOS 내보내기 설정) 통째로 비우면 빈 띠만 남는다
const WIDE_FOOT := 0.3


static func margins(viewport: Viewport) -> Dictionary:
	var out := _measured(viewport)
	if viewport != null and viewport.get_visible_rect().size.x > viewport.get_visible_rect().size.y:
		out["bottom"] = float(out["bottom"]) * WIDE_FOOT
	return out


static func _measured(viewport: Viewport) -> Dictionary:
	var out := { "top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0 }
	if viewport != null and not pretend.is_empty():
		return _pretended(viewport.get_visible_rect().size)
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


static func _pretended(canvas: Vector2) -> Dictionary:
	var k := minf(canvas.x, canvas.y) / float(pretend["short"])
	if canvas.x > canvas.y:
		return { "top": 0.0, "bottom": float(pretend["wide_bottom"]) * k, "left": float(pretend["side"]) * k, "right": float(pretend["side"]) * k }
	return { "top": float(pretend["top"]) * k, "bottom": float(pretend["bottom"]) * k, "left": 0.0, "right": 0.0 }
