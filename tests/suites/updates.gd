## 업데이트 체계 (docs/UPDATES.md): 데이터 패치를 가리고 갈아 끼우기 · 나쁜 묶음 버리기 · 새 소식 창. 서버 쪽은 server/test/live.test.ts, 끝까지는 server_e2e
extends "res://tests/suite.gd"

const HOME := "user://test_live/"
const URL := "http://127.0.0.1:9"
## server/test/live.test.ts 에도 같은 예가 있다
const SAME := "bf14ff9698b0a67d74297e536620ae85385d70bc8c36789116953a90e53e25ac"
const SESSION := "user://test_live_session.json"


## 앱에 든 표를 고쳐서 서버가 보낼 묶음처럼 만든다 → { text, hash }
func _pack(change: Callable = Callable(), over: Dictionary = {}) -> Dictionary:
	var files := LivePatch.shipped()
	if change.is_valid():
		change.call(files)
	var hash := LivePatch.hash_of(files)
	var pack := { "hash": hash, "app": LivePatch.app_version(), "needs": LivePatch.API, "files": files }
	pack.merge(over, true)
	return { "text": JSON.stringify(pack), "hash": hash, "files": files }


## 표 하나를 읽어 고친 뒤 다시 넣는다
func _edit(file: String, change: Callable) -> Callable:
	return func(files: Dictionary) -> void:
		var table: Variant = JSON.parse_string(files[file])
		change.call(table)
		files[file] = JSON.stringify(table)


func _clean() -> void:
	for file: String in [LivePatch.DATA, LivePatch.DATA + ".new", LivePatch.STATE]:
		DirAccess.remove_absolute(HOME + file)


func test_patch_open() -> void:
	var made := []
	for file: String in DirAccess.get_files_at(GameDB.GENERATED_DIR):
		if file.ends_with(".json") and file != "manifest.json":
			made.append(file)
	made.append("balance.json")
	made.sort()
	check(made == Array(LivePatch.FILES), "데이터 패치: 묶음의 파일 = 만들어진 표 전부 + balance (새 표를 만들면 LivePatch.FILES 에도)")
	check(int(GameDB.bal("app.data_api", 0)) == LivePatch.API, "데이터 패치: 표의 모양 번호가 앱과 같다")
	check(LivePatch.hash_of({ "b.json": "가나", "a.json": "" }) == LivePatch.hash_of({ "a.json": "", "b.json": "가나" })
			and LivePatch.hash_of({ "a.json": "1", "b.json": "{\"가\":2}" }) == SAME, "데이터 패치: 지문은 이름 순서와 상관없고 서버와 같은 셈")
	check(GameDB.data_hash == LivePatch.hash_of(LivePatch.shipped()), "데이터 패치: 앱에 든 표의 지문을 안다")
	var good := _pack()
	check(LivePatch.open(good["text"], good["hash"])["error"] == "", "데이터 패치: 멀쩡한 묶음은 연다")
	var cases := {
		"hash": LivePatch.open(good["text"], "0".repeat(64)),
		"unreadable": LivePatch.open(str(good["text"]).left(900), good["hash"]),
		"older_server": LivePatch.open(_pack(Callable(), { "app": "0.0.9" })["text"], good["hash"]),
	}
	for want: String in cases:
		check(cases[want]["error"] == want and (cases[want]["files"] as Dictionary).is_empty(), "데이터 패치: 버리는 까닭 %s" % want)
	var newer := _pack(Callable(), { "needs": LivePatch.API + 1 })
	check(LivePatch.open(newer["text"], newer["hash"])["error"] == LivePatch.WHY_NEWER, "데이터 패치: 표의 모양이 새것이면 새 앱이 필요하다")
	var hero := _pack(_edit("weapons.json", func(t: Dictionary) -> void: t["sword_of_tomorrow"] = t.values()[0]))
	check(LivePatch.open(hero["text"], hero["hash"])["error"] == LivePatch.WHY_NEWER, "데이터 패치: 앱에 그림이 없는 새 무기가 들었으면 새 앱이 필요하다")
	var behind := _pack(_edit("stages.json", func(t: Dictionary) -> void: t.erase(t.keys()[-1])))
	check(LivePatch.open(behind["text"], behind["hash"])["error"] == "older_server", "데이터 패치: 버전이 같아도 앱에 있는 스테이지가 묶음에 없으면 옛 서버다")
	var bare := _pack(func(files: Dictionary) -> void:
		_edit("texts.json", func(t: Dictionary) -> void:
			t.erase("settings.graphics")
			t["news.title"]["ko"] = "바뀐 소식").call(files)
		_edit("balance.json", func(t: Dictionary) -> void: (t["gacha"] as Dictionary).erase("ten_count")).call(files))
	var whole := LivePatch.open(bare["text"], bare["hash"])
	var words: Dictionary = JSON.parse_string(str((whole["files"] as Dictionary).get("texts.json", "{}")))
	var rules: Dictionary = JSON.parse_string(str((whole["files"] as Dictionary).get("balance.json", "{}")))
	check(whole["error"] == "" and words.has("settings.graphics") and words["news.title"]["ko"] == "바뀐 소식" and rules["gacha"].has("ten_count"),
			"데이터 패치: 묶음에 없는 글 · 설정은 앱에 든 것으로 채우고, 있는 것은 서버 값을 쓴다")
	var lost := _pack(func(files: Dictionary) -> void: files.erase("shop.json"))
	check(LivePatch.open(lost["text"], lost["hash"])["error"] == "missing:shop.json", "데이터 패치: 표가 빠졌으면 버린다")
	var extra := _pack(func(files: Dictionary) -> void: files["tomorrow.json"] = "{}")
	check(LivePatch.open(extra["text"], extra["hash"])["error"] == "", "데이터 패치: 모르는 표가 더 있는 것은 괜찮다")


func test_patch_use() -> void:
	var price := int(GameDB.shop["starter"]["price"])
	var word := T.t("news.title")
	var hash := GameDB.data_hash
	var pack := _pack(func(files: Dictionary) -> void:
		_edit("shop.json", func(t: Dictionary) -> void: t["starter"]["price"] = price + 100).call(files)
		_edit("texts.json", func(t: Dictionary) -> void: t["news.title"]["ko"] = "바뀐 소식").call(files))
	check(GameDB.use_live(pack["files"], pack["hash"]) and int(GameDB.shop["starter"]["price"]) == price + 100 and GameDB.data_hash == pack["hash"], "데이터 패치: 값이 바뀌고 지문도 새것")
	check(Profile.language() != "ko" or T.t("news.title") == "바뀐 소식", "데이터 패치: 글자도 바뀐다")
	var bad := _pack(_edit("gacha.json", func(t: Array) -> void: t[0]["item"] = "no_such_item"))
	check(not GameDB.use_live(bad["files"], bad["hash"]) and int(GameDB.shop["starter"]["price"]) == price and GameDB.data_hash == hash and GameDB.load_errors.is_empty(),
			"데이터 패치: 읽다가 문제가 있으면 앱에 든 표로 돌아간다")
	var empty := _pack(func(files: Dictionary) -> void: files["monsters.json"] = "{}")
	check(not GameDB.use_live(empty["files"], empty["hash"]) and not GameDB.monsters.is_empty(), "데이터 패치: 게임을 시작할 수 없는 묶음도 앱에 든 표로")
	check(GameDB.use_live({}) and T.t("news.title") == word and GameDB.data_hash == hash, "데이터 패치: 비우면 앱에 든 표")


func test_patch_keep() -> void:
	var was := LivePatch.home
	LivePatch.home = HOME
	_clean()
	var pack := _pack(_edit("shop.json", func(t: Dictionary) -> void: t["starter"]["price"] = 777))
	check(LivePatch.stored().is_empty(), "데이터 패치: 받은 적이 없으면 비어 있다")
	check(LivePatch.keep(pack["text"], pack["hash"]) and LivePatch.stored()["hash"] == pack["hash"], "데이터 패치: 받아 두면 다음에 켤 때 쓴다")
	LivePatch.settled()
	for i: int in LivePatch.MAX_CRASHES:
		check(not LivePatch.stored().is_empty(), "데이터 패치: 로비에 못 가고 꺼진 것 %d번까지는 다시 써 본다" % i)
	check(LivePatch.stored().is_empty() and LivePatch.refused(pack["hash"]) == "crash_loop" and not FileAccess.file_exists(HOME + LivePatch.DATA), "데이터 패치: 잇달아 못 가면 버리고 하루 동안 받지 않는다")
	check(LivePatch.refused("other") == "", "데이터 패치: 다른 묶음은 받는다")
	LivePatch._write({ "refused": pack["hash"], "refused_app": LivePatch.app_version(), "refused_at": int(Time.get_unix_time_from_system()) - LivePatch.REFUSE_SEC - 5, "why": "load" })
	check(LivePatch.refused(pack["hash"]) == "", "데이터 패치: 하루가 지나면 다시 해 본다")
	LivePatch.keep(pack["text"], pack["hash"])
	var f := FileAccess.open(HOME + LivePatch.DATA, FileAccess.WRITE)
	f.store_string(str(pack["text"]).replace("777", "111"))
	f.close()
	check(LivePatch.stored().is_empty() and LivePatch.stored().is_empty(), "데이터 패치: 기기에 둔 파일이 상했거나 고쳐졌으면 버린다")
	_clean()
	LivePatch.home = was


func test_feed() -> void:
	var was := LivePatch.home
	LivePatch.home = HOME
	_clean()
	Backend.use_mode(Backend.MODE_HTTP, URL, SESSION)
	var feed := Backend.live
	feed.set_process(false)
	feed.patching = true
	var pack := _pack(_edit("shop.json", func(t: Dictionary) -> void: t["starter"]["price"] = 888))
	feed.take('{"now":"%sZ","latest":"9.9.9","maintenance":{"from":"2099-01-01T00:00:00.000Z","until":null},"notices":[],"data":{"hash":"%s"}}' % [Time.get_datetime_string_from_system(true), GameDB.data_hash])
	check(feed.news["latest"] == "9.9.9" and int(feed.news["maintenance"]["from"]) > feed.now() and int(feed.news["maintenance"]["until"]) == 0 and not feed._busy, "소식: 새 버전 · 점검 예고를 읽고, 표가 같으면 받지 않는다")
	feed.take("<html>")
	feed.take('{"now":1,"notices":"x","data":[]}')
	check((feed.news["notices"] as Array).is_empty(), "소식: 모양이 이상한 답에도 멀쩡하다")
	feed.receive(pack["text"], pack["hash"])
	var hash := GameDB.data_hash
	check(feed.patch["hash"] == pack["hash"] and GameDB.data_hash == hash, "소식: 받은 묶음은 차례가 올 때까지 갈아 끼우지 않는다")
	check(feed.apply() and int(GameDB.shop["starter"]["price"]) == 888 and feed.patch.is_empty() and not feed.apply(), "소식: 한 번 갈아 끼운다")
	GameDB.use_live({})
	var newer := _pack(Callable(), { "needs": LivePatch.API + 1 })
	feed.receive(newer["text"], newer["hash"])
	check(feed.needs_app and feed.patch.is_empty() and NetText.error(Backend.ERR_DATA) == T.t("live.need_app"), "소식: 이 앱이 못 읽는 표면 업데이트를 권한다")
	feed.needs_app = false
	var http := Backend.impl() as HttpBackend
	feed._busy = true
	http._on_reply(HTTPRequest.RESULT_SUCCESS, 409, '{"error":"data_outdated"}'.to_utf8_buffer(), [HTTPClient.METHOD_POST, "/v1/gacha/pull", {}, func(_r: Dictionary) -> void: pass, 0, true, ""])
	check(feed.urgent and NetText.error(Backend.ERR_DATA) == T.t("live.outdated"), "소식: 값이 다르다는 답을 받으면 서둘러 새 표를 받는다")
	Backend.use_mode(Backend.MODE_LOCAL)
	check(Backend.live == null, "소식: 서버를 쓰지 않는 실행(스팀 · 기기 안)에는 없다")
	await get_tree().process_frame
	_clean()
	LivePatch.home = was
	DirAccess.remove_absolute(SESSION)


## 로그인으로 계정이 바뀌어 로비를 새로 열 때 받아 둔 표도 같이 갈아 끼운다 (잇달아 두 번 새로 열렸다)
func test_patch_with_account() -> void:
	var was := LivePatch.home
	LivePatch.home = HOME
	_clean()
	Backend.use_mode(Backend.MODE_HTTP, URL, SESSION)
	var feed := Backend.live
	feed.set_process(false)
	var pack := _pack(_edit("shop.json", func(t: Dictionary) -> void: t["starter"]["price"] = 999))
	feed.receive(pack["text"], pack["hash"])
	var stage := Node.new()
	add_child(stage)
	var old_stage := Router.stage
	var old_path := Router.current_path
	Router.stage = stage
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({})
	stage.add_child(lobby)
	await get_tree().process_frame
	lobby._on_account_changed("")
	check(Router.busy and feed.patch.is_empty() and int(GameDB.shop["starter"]["price"]) == 999, "소식: 계정이 바뀌어 새로 열 때 받아 둔 표도 함께 갈아 끼운다")
	while Router.busy:
		await get_tree().process_frame
	stage.queue_free()
	await get_tree().process_frame
	Router.stage = old_stage
	Router.current_path = old_path
	GameDB.use_live({})
	Backend.use_mode(Backend.MODE_LOCAL)
	await get_tree().process_frame
	_clean()
	LivePatch.home = was
	DirAccess.remove_absolute(SESSION)


## 디스코드 단추: 주소를 넣기 전에는 없고, 넣으면 설정 · 새 소식에 생기고, 디스코드 초대가 아닌 주소는 열지 않는다
func test_discord_button() -> void:
	var before: Variant = GameDB.balance["community"]["discord"]
	for url: String in ["", "http://discord.gg/abc", "https://discord.gg.evil.com/abc", "https://evil.com/?https://discord.gg/abc", "https://discord.gg/", "https://discord.gg/abc def", "javascript:alert(1)", "https://discord.com/channels/1/2"]:
		GameDB.balance["community"]["discord"] = url
		check(Community.invite() == "" and Community.button(60.0) == null, "디스코드: 단추 없음 「%s」" % url)
	var saved: Dictionary = Profile.data.duplicate(true)
	Backend.use_mode(Backend.MODE_HTTP, URL, SESSION)
	Backend.live.set_process(false)
	for url: String in ["", "https://discord.gg/5min-Test", "https://discord.com/invite/AbC123"]:
		GameDB.balance["community"]["discord"] = url
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		lobby.enter({})
		add_child(lobby)
		await get_tree().process_frame
		var found := lobby.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == T.t("community.discord"))
		check(found.size() == (0 if url == "" else 2) and (lobby.entry.news.discord_button != null) == (url != ""), "디스코드: 설정과 새 소식에 하나씩, 주소가 없으면 없음 (%d · 「%s」)" % [found.size(), url])
		lobby.queue_free()
		await get_tree().process_frame
	GameDB.balance["community"]["discord"] = before
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.data = saved


## 「공식 커뮤니티」 창: 위 막대의 지구본이 어느 탭에서나 열고, 디스코드 카드는 주소가 있을 때만, 홈페이지는 지금 언어로
func test_community_sheet() -> void:
	var before: Variant = GameDB.balance["community"]["discord"]
	var saved: Dictionary = Profile.data.duplicate(true)
	for url: String in ["", "https://discord.gg/5min-Test"]:
		GameDB.balance["community"]["discord"] = url
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		lobby.enter({})
		add_child(lobby)
		await get_tree().process_frame
		check(lobby._community == null and not lobby.overlay_open(), "커뮤니티: 열기 전에는 만들지 않는다")
		lobby.select_tab("tower", false)
		var globe := lobby._top_row.get_children().filter(func(b: Control) -> bool: return b is Button and (b as Button).accessibility_name == T.t("community.title"))
		check(globe.size() == 1, "커뮤니티: 위 막대에 지구본 하나")
		(globe[0] as Button).pressed.emit()
		var sheet := lobby._community
		check(sheet.visible and lobby.overlay_open() and sheet.site_button != null and (sheet.discord_button != null) == (url != ""), "커뮤니티: 카드 (디스코드 「%s」)" % url)
		lobby.go_back()
		check(not sheet.visible and lobby.current_tab() == "tower", "커뮤니티: 뒤로 가기는 창만 닫는다")
		lobby.open_community()
		check(lobby._community == sheet and sheet.visible, "커뮤니티: 다시 열 때는 만들어 둔 창")
		lobby.queue_free()
		await get_tree().process_frame
	for code: String in GameDB.locales():
		Profile.data["settings"]["language"] = code
		check(Community.site() == "https://5defense.com/" + ("" if code == "ko" else code + "/"), "커뮤니티: 홈페이지 주소 %s" % Community.site())
	GameDB.balance["community"]["discord"] = before
	Profile.data = saved


func test_news_sheet() -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Backend.use_mode(Backend.MODE_HTTP, URL, SESSION)
	Backend.live.set_process(false)
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await get_tree().process_frame
	var sheet := lobby.entry.news
	sheet.set_process(false)
	check(not sheet.visible and not sheet.fresh(), "새 소식: 소식이 없으면 뜨지 않는다")
	var feed := Backend.live
	var soon := feed.now() + 1800
	feed.news = { "latest": "9.9.9", "maintenance": { "from": soon, "until": soon + 3600 }, "notices": [
		{ "id": 7, "kind": "update", "title": { "ko": "바뀐 점", "en": "Changes" }, "body": { "ko": "고쳤어요", "en": "Fixed" }, "popup": true, "at": "2026-12-23T00:00:00.000Z" },
		{ "id": 5, "kind": "notice", "title": { "ko": "공지" }, "body": { "ko": "내용" }, "popup": false, "at": "2026-12-22T00:00:00.000Z" }] }
	check(sheet.fresh(), "새 소식: 못 본 것이 있으면 띄울 차례")
	sheet.open()
	check(sheet.visible and sheet.list.get_child_count() == 4 and sheet.update_button != null and not sheet.fresh(), "새 소식: 점검 예고 · 새 버전 · 공지 둘, 한 번 보면 다시 저절로 뜨지 않는다")
	check(lobby.current_tab() == "battle", "새 소식: 전투 탭 위에")
	lobby.go_back()
	check(not sheet.visible, "새 소식: 뒤로 가기로 닫힌다")
	(feed.news["notices"] as Array).append({ "id": 8, "popup": false })
	check(not sheet.fresh(), "새 소식: 조용한 공지는 저절로 띄우지 않는다")
	(feed.news["notices"] as Array).append({ "id": 9, "popup": true })
	check(sheet.fresh(), "새 소식: 새 공지는 다시 띄운다")
	sheet.open()
	sheet.close()
	feed.news["maintenance"] = { "from": soon + 60, "until": 0 }
	check(sheet.fresh(), "새 소식: 점검 시각이 바뀌면 다시 알린다")
	sheet.open()
	sheet.close()
	lobby._notice_t = 0.0
	sheet._warn()
	var told := lobby._notice_t > 0.0
	lobby._notice_t = 0.0
	sheet._warn()
	check(told and lobby._notice_t == 0.0, "새 소식: 점검이 다가오면 한 번 알리고 되풀이하지 않는다 (%s)" % lobby._notice.text)
	feed.news = { "latest": "", "maintenance": {}, "notices": [] }
	sheet.open()
	check(sheet.list.get_child_count() == 1, "새 소식: 비었으면 비었다고 적는다")
	sheet.close()
	var pack := _pack(_edit("shop.json", func(t: Dictionary) -> void: t["starter"]["price"] = 888))
	feed.patch = { "files": pack["files"], "hash": pack["hash"] }
	lobby.select_tab("weapon", false)
	var opened := []
	var heard := func(path: String) -> void: opened.append(path)
	Router.transition_finished.connect(heard)
	var stage := Node.new()
	add_child(stage)
	Router.stage = stage
	var fade := Router.fade_sec
	Router.fade_sec = 0.0
	sheet._swap()
	for i: int in 600:
		if not opened.is_empty():
			break
		await get_tree().process_frame
	Router.transition_finished.disconnect(heard)
	Router.stage = null
	Router.fade_sec = fade
	var again := stage.get_child(0) as Lobby if stage.get_child_count() > 0 else null
	check(opened == [Routes.LOBBY] and int(GameDB.shop["starter"]["price"]) == 888 and again != null and again.current_tab() == "weapon" and again._notice.text == T.t("live.applied"),
			"새 소식: 받아 둔 표로 갈아 끼우고 보던 탭으로 로비를 다시 연다 %s" % str(opened))
	stage.queue_free()
	GameDB.use_live({})
	lobby.open_mail()
	check(not sheet._idle(), "새 소식: 다른 창이 열려 있으면 끼어들지 않는다")
	lobby.queue_free()
	Backend.use_mode(Backend.MODE_LOCAL)
	await get_tree().process_frame
	DirAccess.remove_absolute(SESSION)
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()
