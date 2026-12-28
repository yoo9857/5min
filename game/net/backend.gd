## 서버와 나누는 경계 (autoload Backend): 재화 · 보유 · 진행을 바꾸는 요청은 화면이 직접 하지 않고 모두 여기로 (lint server-boundary).
## mode (balance backend.mode): local = 폰 안에서 처리 (LocalBackend, 지금까지의 규칙 그대로) / http = 게임 서버가 정한다 (HttpBackend, docs/SERVER.md).
## 요청마다 끝나면 done(result) 를 부른다. result = { ok, error, ...그 요청의 값 }. error 는 짧은 코드 (Backend.ERR_* · 서버 오류 코드).
## local 은 기본으로 바로(같은 프레임에) 부르고, backend.local_delay_sec > 0 이면 그만큼 늦게 부른다 (화면이 기다림을 잘 다루는지 보려고).
extends Node

const TAG := "Backend"
const MODE_LOCAL := "local"
const MODE_HTTP := "http"
## 내보내기 프리셋의 기능 태그: 붙은 빌드는 backend.server_url 의 게임 서버로 (export_presets.cfg custom_features)
const SERVER_FEATURE := "server"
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
## 닉네임에 쓸 수 없는 말 (balance.json nickname, 서버가 정한다)
const ERR_NICKNAME_BANNED := "nickname_banned"
## 값을 치르는 길이 화면에 보인 것과 다르다 (무료를 이미 씀 · 뽑기권이 없음) → 재화를 쓰지 않고 최신 상태만 받아 온다
const ERR_CHANGED := "changed"
## 화면에 보인 확률 · 가격이 서버와 다르다 (표가 바뀌었다) → LiveFeed 가 새 표를 받아 갈아 끼운다
const ERR_DATA := "data_outdated"
## 서버가 문을 닫은 까닭 (gate.kind, server/src/gate.ts)
const GATE_MAINTENANCE := "maintenance"
const GATE_UPDATE := "update"

## 요청이 하나라도 끝나지 않았으면 true (화면이 단추를 잠그고 "처리 중" 을 보인다)
signal busy_changed(on: bool)
## 이 기기의 계정이 서버에서 사라졌다 (다른 기기가 인계 코드로 가져갔거나 지워졌다) → 기기 세이브는 새 게스트로 비웠다. 로비가 새로 열고 안내한다
signal account_lost
## 장터가 그 나라 돈으로 적은 값을 알려 줬다 (StoreDoor.prices)
signal store_changed
## 서버가 문을 닫았거나(점검 · 옛 버전) 다시 열었다 → gate
signal gate_changed

## 문: {} = 열림 / { kind: GATE_*, until: 예상 끝 유닉스 초 (모르면 0) }. 막힌 요청은 끊김(offline)으로 끝나서 밀린 것들이 그대로 남는다
var gate := {}
## 소식 · 데이터 패치 (http 모드에서만, 아니면 null)
var live: LiveFeed
var _impl: Object
var _mode := ""
var _pending := 0
var _raid_starting := false
var _raid_reporting := 0
## local_delay_sec 로 늦춘 요청: [남은 초, op, args]
var _delayed: Array[Array] = []
## 서버 값을 마지막으로 받은 때 (유닉스 초). 켠 뒤의 시계는 아이폰이 잠든 동안 가지 않는다
var _synced_at := 0.0
## 끊겨서 못 맞췄으면 로비에서 이만큼 뒤에 다시 (0 = 할 일 없음)
var _sync_wait := 0.0
var _sync_pause := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var server := server_arg(OS.get_cmdline_user_args()) if OS.is_debug_build() else ""
	if server == "" and OS.has_feature(SERVER_FEATURE):
		server = str(GameDB.bal("backend.server_url", ""))
	if server != "":
		use_mode(MODE_HTTP, server)
		return
	use_mode(str(GameDB.bal("backend.mode", MODE_LOCAL)), str(GameDB.bal("backend.url", "")))


## 개발 실행에서 서버 모드로 켜기: `-- --server=https://api.5defense.com` (python tools/dev_run.py --server ...). 출시 빌드는 보지 않는다
static func server_arg(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with("--server="):
			return arg.trim_prefix("--server=")
	return ""


## 처리 방식을 바꾼다 (설정 · 테스트 · 증거 도구). http 는 url 의 서버, session_path 는 로그인 정보 파일 (테스트가 따로 쓴다)
func use_mode(mode_id: String, url: String = "", session_path: String = "") -> void:
	if _impl is Node:
		(_impl as Node).queue_free()
	if live != null:
		live.queue_free()
		live = null
	_delayed.clear()
	_pending = 0
	_raid_starting = false
	_raid_reporting = 0
	ServerClock.skew = 0
	set_gate({})
	_mode = MODE_HTTP if mode_id == MODE_HTTP else MODE_LOCAL
	if _mode == MODE_HTTP:
		var http := HttpBackend.new()
		http.base_url = url
		if session_path != "":
			http.session_path = session_path
		add_child(http)
		_impl = http
		live = LiveFeed.new()
		live.base_url = url
		add_child(live)
	else:
		_impl = LocalBackend.new()
	GameLog.info(TAG, "처리 방식: %s %s" % [_mode, url if _mode == MODE_HTTP else ""])


func set_gate(next: Dictionary) -> void:
	if gate != next:
		gate = next
		gate_changed.emit()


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


## 산 것 복원 (한 번만 사는 것) → { ok, error, count }
func restore_purchases(done: Callable) -> void:
	_run("restore_purchases", [], done)


## 강화 한 단계 → { ok, error, level }
func enhance(pool: String, item: String, done: Callable) -> void:
	_run("enhance", [pool, item], done)


## 오로라 한 단계 → { ok, error, step }
func raise_aura(pool: String, item: String, done: Callable) -> void:
	_run("raise_aura", [pool, item], done)


## 전투 시작을 알린다 (http: 서버가 시작 시각을 적어 두고 보고 때 확인). 기다리지 않는다.
## class_id = 출전 용사 (무한 모드 랭킹 줄의 얼굴, 서버가 보유를 확인한다)
func start_battle(stage_id: String, battle_mode: String = "story", class_id: String = "") -> void:
	_impl.call("start_battle", stage_id, battle_mode, class_id)


## 승인된 판 ID를 받은 뒤에만 시작한다. 같은 조건 재도전은 직전 첫 방향을 넘긴다.
func start_raid(class_id: String, done: Callable, first_side: String = "") -> void:
	if _raid_starting:
		if done.is_valid():
			done.call({ "ok": false, "error": ERR_BUSY, "battle_id": "" })
		return
	var source := _impl
	_raid_starting = true
	_run("start_raid", [class_id, first_side], func(result: Dictionary) -> void:
		if source != _impl:
			return
		_raid_starting = false
		if done.is_valid():
			done.call(result))


## 전투 결과 → { ok, error, pending, stars, first_clear, reward, next, ad_offer } (ad_offer = 광고 보상 제안, {} = 없음).
## pending = 끊겨서 대기열에 남김 (다음 sync 때 보내 기록 · 보상). ok 도 pending 도 아니면 기록되지 않았다 — 이번 판 보상도 없다
func report_battle(stage_id: String, victory: bool, summary: Dictionary, done: Callable) -> void:
	var raid: bool = summary.get("mode") == "boss" or summary.has("raid_battle_id")
	_run("report_battle", [stage_id, victory, summary.duplicate(true) if raid else summary], done, raid)


## 결과 화면의 광고 보상 (docs/ADS.md): report_battle 결과의 ad_offer { id, base, mult } 를 광고를 끝까지 본 뒤 한 번 받는다
## → { ok, error, bonus, mult }. claimed = 이미 받음 · 없는 제안, limit = 오늘 다 받음, offline = 연결되면 같은 요청으로 다시 (http)
func claim_ad_bonus(offer_id: String, done: Callable) -> void:
	_run("claim_ad_bonus", [offer_id], done)


## 준비 화면에서 정산이 끝나기 전에 예상 보상을 확정된 것처럼 보여 주지 않는다.
func raid_pending() -> bool:
	return _raid_reporting > 0 or (is_online() and (_impl as HttpBackend).raid_pending())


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


## 친구 초대 정보 → { ok, error, code, friends(첫 스테이지를 깬 친구 수), list: [{ nickname, cleared }], redeemed, paid, can_redeem, milestones: [{ friends, coins, gems, tickets, sent }], invitee, inviter, max_friends }.
## 서버가 있어야 한다 (local = offline)
func invite_info(done: Callable) -> void:
	_run("invite_info", [], done)


## 친구의 초대 코드 등록 → { ok, error, inviter, paid(보상을 바로 받았나: 아니면 첫 스테이지를 깰 때) }. not_found · self · already · expired · device_used
func redeem_invite(code: String, done: Callable) -> void:
	_run("redeem_invite", [code], done)


## 쿠폰 등록 → { ok, error, code, reward: { coins, gems, tickets, items }, mail_id }. 보상은 우편으로 온다 (docs/SERVER.md "쿠폰").
## format · not_found · already · closed · not_started · expired · sold_out · too_many_tries · offline. 서버가 있어야 한다 (local = offline)
func redeem_coupon(code: String, done: Callable) -> void:
	_run("redeem_coupon", [code], done)


## 랭킹 (docs/RANKING.md): board = boss · endless · stars, period = week · all (별은 all 만)
## → { ok, error, board, total, ends_in (이번 주가 끝날 때까지 초, all = 0), top: [{ rank, nickname, score, tiebreak, class_id, me }],
##     me: { rank, score, tiebreak, class_id, hidden } 또는 null, around: [내가 top 밖일 때 내 앞뒤 줄] }.
## 점수: 보스 = 경과 ms (작을수록 앞), 무한 모드 = 버틴 초, 별 = 개수. tiebreak: 보스 = 수호석 잔량, 무한 모드 = 처치
func ranking(board: String, period: String, done: Callable) -> void:
	_run("ranking", [board, period], done)


## 순위에서 본 이름을 신고한다 (ref = 그 줄의 표). 신고한 이름은 서버가 나에게 늘 가려서 보낸다
func report_name(board: String, period: String, ref: String, done: Callable) -> void:
	_run("report_name", [board, period, ref], done)


## 닉네임을 정한다 → { ok, error }
func set_nickname(name_text: String, done: Callable) -> void:
	_run("set_nickname", [name_text], done)


## 서버 값으로 맞춘다 (http: 로그인 · 상태 받기 · 끊겨서 못 보낸 전투 결과 다시 보내기). local 은 바로 끝 → { ok, error }
func sync(done: Callable = Callable()) -> void:
	_sync_wait = 0.0
	_run("sync", [], func(r: Dictionary) -> void:
		if str(r.get("error", "")) == "":
			_synced_at = Time.get_unix_time_from_system()
			_sync_pause = 0.0
		elif ServerReply.unsure(str(r["error"])):
			_sync_pause = clampf(_sync_pause * 3.0, 5.0, 60.0)
			_sync_wait = _sync_pause
		if done.is_valid():
			done.call(r))


## 무한 모드를 하다 앱이 뒤로 갈 때 · 돌아왔을 때 (HttpBackend.keep_draft)
func keep_draft(summary: Dictionary) -> void:
	if _impl.has_method("keep_draft"):
		_impl.call("keep_draft", summary)


func drop_draft() -> void:
	if _impl.has_method("drop_draft"):
		_impl.call("drop_draft")


## 복귀한 순간은 망이 아직 안 붙어 있을 때가 많다: 로비에 있는 동안 5 · 15 · 45 · 60초마다 다시 맞춘다
func _retry_sync(delta: float) -> void:
	if _sync_wait <= 0.0 or Router.current_path == Routes.BATTLE or Legal.pending():
		return
	_sync_wait -= delta
	if _sync_wait <= 0.0:
		sync()


## 계정을 지운다 (스토어 정책) → { ok, error }. 성공하면 이 기기의 세이브도 처음으로
func delete_account(done: Callable) -> void:
	_run("delete_account", [], done)


## 계정 잇기 (docs/SERVER.md "계정"). 서버가 있어야 한다 (local = offline).
## 계정 정보 → { ok, error, account: { guest, providers: [연결된 로그인], transfer_code, available: [서버가 받는 로그인], merge_ready_at } }
func account_info(done: Callable) -> void:
	_run("account_info", [], done)


## 로그인 연결 (기기의 로그인 창 → 서버) → { ok, error, result, account, conflict }.
## result: linked = 이 계정에 붙음 / switched · merged = 이 기기가 그 계정이 됨 (기기 세이브를 비우고 서버 값으로) / conflict = 고르기를 기다림
## conflict = { ticket, via, guest, can_merge, must_merge, merge_ready_at, mine: 요약, other: 요약 }. 요약 = { nickname, stars, heroes, coins, gems, plays, paid, last_seen }
func link_account(provider: String, done: Callable) -> void:
	_run("link_account", [provider], done)


## 브라우저 로그인(구글)을 기다리는 중이면 그만둔다 → 그 link_account 는 error = cancelled
func cancel_login() -> void:
	if _impl.has_method("cancel_login"):
		_impl.call("cancel_login")


## 고르기: choice = merge (게스트를 그 계정에 합침) · switch (이 기기를 그 계정으로) → link_account 와 같은 모양
func resolve_account(ticket: String, choice: String, done: Callable) -> void:
	_run("resolve_account", [ticket, choice], done)


## 로그인 연결 해제 → { ok, error, account }. 마지막 수단이면 force 없이는 error = last_login
func unlink_account(provider: String, force: bool, done: Callable) -> void:
	_run("unlink_account", [provider, force], done)


## 인계 코드 만들기 (예전 코드는 무효) → { ok, error, code, account }. 코드는 이때 한 번만 보인다 (서버는 원문을 갖지 않는다)
func make_transfer_code(done: Callable) -> void:
	_run("make_transfer_code", [], done)


## 인계 코드로 불러오기 → link_account 와 같은 모양 (인계 = 옮기기: 코드는 없어지고 그 계정의 다른 기기는 로그아웃)
func use_transfer_code(code: String, done: Callable) -> void:
	_run("use_transfer_code", [code], done)


## 앱이 다시 앞으로 오면 서버 값을 다시 받는다 (하루가 바뀌어 무료 뽑기가 생겼을 수 있다) — resync_sec 에 한 번까지
func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_RESUMED and what != NOTIFICATION_APPLICATION_FOCUS_IN:
		return
	if is_online() and absf(Time.get_unix_time_from_system() - _synced_at) > float(GameDB.bal("backend.resync_sec", 60.0)):
		sync()


func _run(op: String, args: Array, done: Callable, raid_report := false) -> void:
	var source := _impl
	if raid_report:
		_raid_reporting += 1
	_pending += 1
	if _pending == 1:
		busy_changed.emit(true)
	var finish := func(result: Dictionary) -> void:
		if source != _impl:
			return
		if raid_report:
			_raid_reporting -= 1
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
	_retry_sync(delta)
	var due: Array[Array] = []
	for job: Array in _delayed:
		job[0] = float(job[0]) - delta
		if float(job[0]) <= 0.0:
			due.append(job)
	for job: Array in due:
		_delayed.erase(job)
		_impl.callv(str(job[1]), job[2])
