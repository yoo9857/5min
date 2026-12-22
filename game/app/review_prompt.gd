## 스토어 리뷰 창 (Android = Google Play 인앱 리뷰, 네이티브 플러그인 FiveReview = native/android/sign_in). 다른 기기에는 없다.
## balance review.after_stage 를 깬 뒤 이기고 로비에 돌아오면 한 번: 로비에 붙어 지도 연출 · 알림 · 열린 창이 끝나기를 기다렸다가 청하고 사라진다.
## Play 정책 — 어기면 앱이 내려갈 수 있다: 리뷰 · 평점의 대가로 보상을 주지 않는다 · 창을 띄우기 전에 "재밌나요?" 같은 질문이나 별점 부탁을 하지 않는다 ·
## 이 창을 여는 단추를 두지 않는다 (구글이 횟수를 막아 안 뜰 수 있다). 그래서 첫 클리어 선물(ClearGift)은 리뷰와 상관없이 모두에게 간다
class_name ReviewPrompt
extends Node

const NATIVE := "FiveReview"
const NATIVE_DONE := "review_done"
const ASKED := "review_asked"

var _lobby: Lobby
var _wait := float(GameDB.bal("review.delay_sec", 0.0))


## 이번에 깨고 돌아온 스테이지 (cleared, "" = 이긴 판이 아님) 뒤에 리뷰 창을 띄울 차례인가
static func due(cleared: String) -> bool:
	var after := str(GameDB.bal("review.after_stage", ""))
	return cleared != "" and after != "" and Engine.has_singleton(NATIVE) and Profile.stage_stars(after) > 0 and not bool(Profile.setting(ASKED))


## 띄울 차례면 로비에 붙인다 (아니면 null)
static func attach(lobby: Lobby, cleared: String) -> ReviewPrompt:
	if not due(cleared):
		return null
	var prompt := ReviewPrompt.new()
	prompt._lobby = lobby
	lobby.add_child(prompt)
	return prompt


## 리뷰 창을 청한다. 오류 없이 끝났으면 다시 묻지 않고, 안 됐으면(스토어 없음 · 오프라인) 다음에 깼을 때 다시
static func request() -> void:
	var plugin := Engine.get_singleton(NATIVE)
	if not plugin.is_connected(NATIVE_DONE, _on_done):
		plugin.connect(NATIVE_DONE, _on_done)
	plugin.call("request")


static func _on_done(ok: bool) -> void:
	if ok:
		Profile.set_setting(ASKED, true)


## 전투 탭에서 연출 · 알림이 끝나고 열린 창이 없을 때만 시간이 간다 (구글 창이 게임 창과 겹치지 않게)
func _process(delta: float) -> void:
	if _lobby.current_tab() != Lobby.HOME_TAB or _lobby._notice_t > 0.0 or _lobby.consent.visible or _lobby.overlay_open() or _lobby._battle_page.stage_map.is_celebrating():
		return
	_wait -= delta
	if _wait < 0.0:
		set_process(false)
		request()
		queue_free()
