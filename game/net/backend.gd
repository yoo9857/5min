## 서버와 나누는 경계 (autoload Backend): 재화 · 보유 · 진행을 바꾸는 요청은 화면이 직접 하지 않고 모두 여기로 (lint server-boundary).
## mode (balance backend.mode): local = 폰 안에서 처리 (LocalBackend, 지금까지의 규칙 그대로) / http = 게임 서버가 정한다 (HttpBackend, docs/SERVER.md).
## 요청마다 끝나면 done(result) 를 부른다. result = { ok, error, ...그 요청의 값 }. error 는 짧은 코드 (Backend.ERR_* · 서버 오류 코드).
## local 은 기본으로 바로(같은 프레임에) 부르고, backend.local_delay_sec > 0 이면 그만큼 늦게 부른다 (화면이 기다림을 잘 다루는지 보려고).
extends Node

const TAG := "Backend"
const MODE_LOCAL := "local"
const MODE_HTTP := "http"
## 화면이 아는 공통 오류
const ERR_OFFLINE := "offline"
const ERR_BUSY := "busy"
const ERR_SHORT := "short"
const ERR_SOLD_OUT := "sold_out"
const ERR_STORE := "store_soon"
const ERR_ALREADY := "already"
const ERR_NOT_DONE := "not_done"
const ERR_LOCKED := "locked"
const ERR_CLOSED := "closed"

## 요청이 하나라도 끝나지 않았으면 true (화면이 단추를 잠그고 "처리 중" 을 보인다)
signal busy_changed(on: bool)

var _impl: Object
var _mode := ""
var _pending := 0
## local_delay_sec 로 늦춘 요청: [남은 초, op, args]
var _delayed: Array[Array] = []
var _last_sync_msec := -1000000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	use_mode(str(GameDB.bal("backend.mode", MODE_LOCAL)), str(GameDB.bal("backend.url", "")))


## 처리 방식을 바꾼다 (설정 · 테스트 · 증거 도구). http 는 url 의 서버, session_path 는 로그인 정보 파일 (테스트가 따로 쓴다)
func use_mode(mode_id: String, url: String = "", session_path: String = "") -> void:
	if _impl is Node:
		(_impl as Node).queue_free()
	_delayed.clear()
	_mode = MODE_HTTP if mode_id == MODE_HTTP else MODE_LOCAL
	if _mode == MODE_HTTP:
		var http := HttpBackend.new()
		http.base_url = url
		if session_path != "":
			http.session_path = session_path
		add_child(http)
		_impl = http
	else:
		_impl = LocalBackend.new()
	GameLog.info(TAG, "처리 방식: %s %s" % [_mode, url if _mode == MODE_HTTP else ""])


func mode() -> String:
	return _mode


func is_online() -> bool:
	return _mode == MODE_HTTP


func busy() -> bool:
	return _pending > 0


## 지금 쓰는 처리기 (테스트 · 증거 도구가 HttpBackend 상태를 본다)
func impl() -> Object:
	return _impl


## 뽑기 → { ok, error, items: [{ item, rarity, pickup, new, count }], free, ticket }
func pull(pool: String, count: int, done: Callable) -> void:
	_run("pull", [pool, count], done)


## 상점 구매 → { ok, error }
func buy(item_id: String, done: Callable) -> void:
	_run("buy", [item_id], done)


## 강화 한 단계 → { ok, error, level }
func enhance(pool: String, item: String, done: Callable) -> void:
	_run("enhance", [pool, item], done)


## 전투 시작을 알린다 (http: 서버가 시작 시각을 적어 두고 보고 때 확인). 기다리지 않는다
func start_battle(stage_id: String, battle_mode: String = "story") -> void:
	_impl.call("start_battle", stage_id, battle_mode)


## 전투 결과 → { ok, error, stars, first_clear, reward, next }
func report_battle(stage_id: String, victory: bool, summary: Dictionary, done: Callable) -> void:
	_run("report_battle", [stage_id, victory, summary], done)


## 챕터 별 상자 → { ok, error, coins }
func claim_chest(chapter_id: String, index: int, done: Callable) -> void:
	_run("claim_chest", [chapter_id, index], done)


## 오늘 출석 보상 → { ok, error, day (1 부터), coins, gems, tickets: { pool: 장수 } }. 오늘 이미 받았으면 error = already
func claim_attendance(done: Callable) -> void:
	_run("claim_attendance", [], done)


## 끝낸 일일 미션의 보상 → { ok, error, coins, gems, tickets }. 아직이면 not_done, 이미 받았으면 already
func claim_daily(mission_id: String, done: Callable) -> void:
	_run("claim_daily", [mission_id], done)


## 일일 미션 점수 상자 → { ok, error, coins, gems, tickets }. 점수가 모자라면 locked, 이미 받았으면 already
func claim_daily_chest(index: int, done: Callable) -> void:
	_run("claim_daily_chest", [index], done)


## 끝낸 이벤트 미션의 보상 → { ok, error, coins, gems, tickets }. not_done · already · closed(기간 밖)
func claim_event_mission(event_id: String, mission_id: String, done: Callable) -> void:
	_run("claim_event_mission", [event_id, mission_id], done)


## 출석 이벤트의 오늘 보상 → { ok, error, day, coins, gems, tickets }. already · closed
func claim_event_login(event_id: String, done: Callable) -> void:
	_run("claim_event_login", [event_id], done)


## 우편함 목록 → { ok, error, mails: [{ id, kind, title, body, coins, gems, tickets, items, created, expires (유닉스 초), claimed }] }
func mail_list(done: Callable) -> void:
	_run("mail_list", [], done)


## 우편 하나 받기 → { ok, error, coins, gems, tickets }. already · expired · not_found
func claim_mail(mail_id: int, done: Callable) -> void:
	_run("claim_mail", [mail_id], done)


## 받을 수 있는 우편 모두 → { ok, error, count, coins, gems, tickets }
func claim_all_mail(done: Callable) -> void:
	_run("claim_all_mail", [], done)


## 친구 초대 정보 → { ok, error, code, friends, list: [{ nickname }], redeemed, can_redeem, milestones: [{ friends, coins, gems, tickets, sent }], invitee, inviter, max_friends }.
## 서버가 있어야 한다 (local = offline)
func invite_info(done: Callable) -> void:
	_run("invite_info", [], done)


## 친구의 초대 코드 등록 → { ok, error, inviter }. not_found · self · already · expired · device_used
func redeem_invite(code: String, done: Callable) -> void:
	_run("redeem_invite", [code], done)


## 랭킹 → { ok, error, top: [{ rank, nickname, score, me }], me: { rank, score } 또는 null }
func ranking(board: String, done: Callable) -> void:
	_run("ranking", [board], done)


## 닉네임을 정한다 → { ok, error }
func set_nickname(name_text: String, done: Callable) -> void:
	_run("set_nickname", [name_text], done)


## 서버 값으로 맞춘다 (http: 로그인 · 상태 받기 · 끊겨서 못 보낸 전투 결과 다시 보내기). local 은 바로 끝 → { ok, error }
func sync(done: Callable = Callable()) -> void:
	_last_sync_msec = Time.get_ticks_msec()
	_run("sync", [], done)


## 계정을 지운다 (스토어 정책) → { ok, error }. 성공하면 이 기기의 세이브도 처음으로
func delete_account(done: Callable) -> void:
	_run("delete_account", [], done)


## 앱이 다시 앞으로 오면 서버 값을 다시 받는다 (하루가 바뀌어 무료 뽑기가 생겼을 수 있다) — resync_sec 에 한 번까지
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_RESUMED and what != NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	if is_online() and Time.get_ticks_msec() - _last_sync_msec > int(float(GameDB.bal("backend.resync_sec", 60.0)) * 1000.0):
		sync()


func _run(op: String, args: Array, done: Callable) -> void:
	_pending += 1
	if _pending == 1:
		busy_changed.emit(true)
	var finish := func(result: Dictionary) -> void:
		_pending = maxi(0, _pending - 1)
		if _pending == 0:
			busy_changed.emit(false)
		if not result.has("ok"):
			result["ok"] = str(result.get("error", "")) == ""
		if done.is_valid():
			done.call(result)
	var delay := float(GameDB.bal("backend.local_delay_sec", 0.0))
	if _mode == MODE_LOCAL and delay > 0.0:
		_delayed.append([delay, op, args + [finish]])
		return
	_impl.callv(op, args + [finish])


func _process(delta: float) -> void:
	var due: Array[Array] = []
	for job: Array in _delayed:
		job[0] = float(job[0]) - delta
		if float(job[0]) <= 0.0:
			due.append(job)
	for job: Array in due:
		_delayed.erase(job)
		_impl.callv(str(job[1]), job[2])
