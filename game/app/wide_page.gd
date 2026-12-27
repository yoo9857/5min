## 가로 화면의 로비 페이지 자리. 논리 높이가 세로와 같은 1280 이라 그대로 두면 글자와 단추가 폰에서 절반 크기로 보인다
## → 페이지를 통째로 키워(zoom) 놓고, 페이지는 줄어든 좌표(폭 1240 이상)에서 가로 전용 배치를 짠다.
## 글자는 키운 만큼 다시 새겨 흐려지지 않게 한다 (뷰포트 oversampling). 세로 화면에서는 아무것도 바꾸지 않는다.
extends RefCounted

const BookArt := preload("res://game/app/pages/book_art.gd")
const LateArt := preload("res://game/ui/late_art.gd")
## 가로 배치가 편하게 들어가는 폭. 화면이 이보다 넓은 만큼 키운다
const ROOM := 1240.0
const MOST := 1.5
## 페이지 칸이 이만큼은 옆으로 길어야 가로 배치 (거의 정사각형인 창은 세로 배치 그대로)
const SHAPE := 1.05
## 지금 화면에 있는 페이지 수: 모두 떠난 뒤에만 책 그림을 놓고 글자 해상도를 되돌린다 (언어를 바꿔 새 로비가 바로 이어질 때 새 화면의 글자가 흐려지지 않게)
static var _pages := 0


static func zoom(area: Vector2) -> float:
	return clampf(area.x / ROOM, 1.0, MOST)


## 이 페이지를 가로 배치로 그릴까 (부모 칸이 없는 단독 페이지는 세로)
static func suits(page: Control) -> bool:
	var host := page.get_parent_control()
	return host != null and ScreenMode.landscape(page) and host.size.x >= host.size.y * SHAPE


## 부모 칸과 창 크기가 바뀔 때마다 refit(페이지의 메서드 — 페이지가 사라지면 저절로 끊긴다)을 부른다. 처음 한 번은 바로
static func follow(page: Control, refit: Callable) -> void:
	var host := page.get_parent_control()
	if host != null:
		host.resized.connect(refit)
		page.get_viewport().size_changed.connect(refit)
		page.tree_exiting.connect(_leave.bind(page.get_viewport()))
		_pages += 1
	refit.call()


## 페이지 안의 칸이 페이지 좌표로 어디인가 (펼침 목록 자리). 전역 좌표는 키운 배율이 섞여 있다
static func spot(page: Control, node: Control) -> Rect2:
	return page.get_global_transform().affine_inverse() * node.get_global_rect()


static func place(page: Control, wide: bool) -> void:
	if not wide:
		if page.anchor_right < 1.0:
			page.scale = Vector2.ONE
			page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_engrave(page, 1.0)
		return
	var area := page.get_parent_control().size
	var k := zoom(area)
	page.set_anchors_preset(Control.PRESET_TOP_LEFT, true)
	page.scale = Vector2.ONE * k
	page.size = area / k
	_engrave(page, k)


static func _engrave(page: Control, k: float) -> void:
	var view := page.get_viewport()
	var want := view.get_stretch_transform().get_scale().y * k if k > 1.0 else 0.0
	if not is_equal_approx(view.oversampling_override, want):
		view.oversampling_override = want


## 책 그림을 놓는다. 로비의 페이지가 하나라도 있으면 그 종이도 같은 그림이라 놓지 않는다: 놓으면 뒤에 있던 책이 흰 판이 된다 (설정 · 가이드북을 닫을 때).
## 전투에서 연 설정 책은 뒤에 페이지가 없으므로 닫으면 바로 놓는다
static func release_book() -> void:
	if _pages == 0:
		BookArt.close()


## 값을 바꾸면 뷰포트가 size_changed 를 알리므로, 화면이 다 빠진 다음 프레임에 되돌린다
static func _leave(view: Viewport) -> void:
	_pages -= 1
	LateArt.drain()
	_rest.call_deferred(view.get_instance_id())


static func _rest(id: int) -> void:
	release_book()
	var view := instance_from_id(id) as Viewport
	if _pages == 0 and view != null and view.oversampling_override > 0.0:
		view.oversampling_override = 0.0
