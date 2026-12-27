## 데이터 패치 (docs/UPDATES.md): 서버가 지금 쓰는 표 묶음(숫자 · 글자)을 받아 앱에 든 것 대신 쓴다. 스토어 심사 없이 값 · 글 · 일정을 고치고, 서버와 앱의 확률 · 가격이 늘 같다.
## 여기는 묶음이 쓸 만한지 가리고 기기에 두는 일만 한다. 언제 묻고 언제 갈아 끼우는지는 LiveFeed · NewsSheet, 표를 읽는 것은 GameDB.
## 하나라도 어긋나면 통째로 버리고 앱에 든 것으로 돈다. 갈아 끼운 뒤 로비에 닿지 못하고 꺼지기를 되풀이하면 그 묶음을 버리고 하루 동안 받지 않는다.
class_name LivePatch
extends RefCounted

const TAG := "LivePatch"
## 이 앱이 아는 표의 모양. 옛 앱이 잘못 읽을 새 규칙을 표에 넣을 때 balance app.data_api 와 함께 올린다 → 옛 앱은 그 묶음을 받지 않는다
const API := 2
## 묶음에 드는 파일 = data/generated 의 모든 표 + balance.json (테스트가 폴더와 맞춰 본다)
const FILES: Array[String] = ["attendance.json", "balance.json", "chapters.json", "classes.json", "elements.json", "endless_rifts.json", "endless_waves.json", "event_login.json", "event_missions.json", "events.json", "frost_foes.json", "gacha.json",
	"gacha_seasons.json", "hero_towers.json", "hides.json", "missions.json", "monsters.json", "part_sets.json", "shop.json", "skills.json", "stage_waves.json", "stages.json", "texts.json", "tower_parts.json", "towers.json",
	"upgrades.json", "waves.json", "weapon_types.json", "weapons.json", "wings.json"]
## 그림 · 코드가 앱에 있어야 하는 표: 앱이 모르는 id 가 들어 있으면 새 앱이 필요한 묶음이다
const NEEDS_ART: Array[String] = ["classes.json", "monsters.json", "skills.json", "weapons.json", "weapon_types.json", "tower_parts.json", "towers.json", "hero_towers.json", "chapters.json", "stages.json", "wings.json", "elements.json", "hides.json"]
## 이름으로 찾아 쓰는 표: 묶음에 없는 이름은 앱에 든 것으로 채운다 (안 채우면 화면에 글 대신 이름이 나오고, 새 화면의 설정이 빈다)
const FILLED: Array[String] = ["texts.json", "balance.json"]
const MAX_CRASHES := 3
const REFUSE_SEC := 86400
## 쓰지 않는 까닭 (기록에 남는 짧은 말): unreadable · hash · older_server · missing:<파일> · shape:<파일> · load (읽다가 문제) · crash_loop 와
const WHY_NEWER := "needs_newer_app"
const DATA := "data.json"
const STATE := "state.json"

## 받은 것을 두는 곳 (테스트는 따로)
static var home := "user://live/"


## 데이터 패치를 쓰는 실행인가: 게임 서버에 붙는 내보낸 빌드만. 소스에서 도는 개발 실행은 고치고 있는 표를 그대로 봐야 한다
static func enabled() -> bool:
	return OS.has_feature("server") and not OS.has_feature("editor")


## 지문: 이름 순서로 "이름\n바이트 수\n내용" 을 이어 sha256 (server/src/live.ts hashFiles 와 같은 셈)
static func hash_of(files: Dictionary) -> String:
	var names := files.keys()
	names.sort()
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_SHA256)
	for name: String in names:
		var raw := str(files[name]).to_utf8_buffer()
		sum.update(("%s\n%d\n" % [name, raw.size()]).to_utf8_buffer())
		if not raw.is_empty():
			sum.update(raw)
	return sum.finish().hex_encode()


## 앱에 든 표들 (이름 → 글 그대로)
static func shipped() -> Dictionary:
	var out := {}
	for name: String in FILES:
		out[name] = FileAccess.get_file_as_string(path_of(name))
	return out


static func path_of(name: String) -> String:
	return GameDB.BALANCE_PATH if name == "balance.json" else GameDB.GENERATED_DIR + name


static func app_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0")).get_slice(" ", 0)


## a 가 b 보다 옛 버전인가 (1.10 > 1.9)
static func older(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i: int in maxi(x.size(), y.size()):
		var d := (x[i].to_int() if i < x.size() else 0) - (y[i].to_int() if i < y.size() else 0)
		if d != 0:
			return d < 0
	return false


## 서버가 보낸 묶음을 열어 본다 → { files, error }. want = /v1/live 가 말한 지문.
## 앱에 있는 스테이지 · 마물이 묶음에 없으면 버전 숫자가 같아도 옛 서버다 (배포하기 전에 폰에 깐 시험판): 받으면 새 장이 앱에서 사라진다
static func open(text: String, want: String) -> Dictionary:
	var pack: Variant = JsonIO.parse(text, "live")["data"]
	if not (pack is Dictionary) or not ((pack as Dictionary).get("files") is Dictionary):
		return _no("unreadable")
	var files: Dictionary = pack["files"]
	if want == "" or hash_of(files) != want:
		return _no("hash")
	if int(pack.get("needs", 1)) > API:
		return _no(WHY_NEWER)
	if older(str(pack.get("app", "")), app_version()):
		return _no("older_server")
	for name: String in FILES:
		if not files.has(name) or JsonIO.parse(str(files[name]), name)["data"] == null:
			return _no("missing:" + name)
	for name: String in NEEDS_ART:
		var mine: Dictionary = JsonIO.read(path_of(name))["data"]
		var theirs: Variant = JsonIO.parse(str(files[name]), name)["data"]
		if not (theirs is Dictionary):
			return _no("shape:" + name)
		for id: String in (theirs as Dictionary):
			if not mine.has(id):
				return _no(WHY_NEWER)
		for id: String in mine if not older(app_version(), str(pack.get("app", ""))) else {}:
			if not (theirs as Dictionary).has(id):
				return _no("older_server")
	for name: String in FILLED:
		var table: Variant = JsonIO.parse(str(files[name]), name)["data"]
		if not (table is Dictionary):
			return _no("shape:" + name)
		if _fill(table, JsonIO.read(path_of(name))["data"]):
			files[name] = JSON.stringify(table)
	return { "files": files, "error": "" }


## theirs 에 없는 이름만 mine 에서 (있는 값은 서버 것 그대로). 채운 것이 있으면 true
static func _fill(theirs: Dictionary, mine: Dictionary) -> bool:
	var filled := false
	for key: String in mine:
		if not theirs.has(key):
			theirs[key] = mine[key]
			filled = true
		elif theirs[key] is Dictionary and mine[key] is Dictionary:
			filled = _fill(theirs[key], mine[key]) or filled
	return filled


static func _no(why: String) -> Dictionary:
	return { "files": {}, "error": why }


## 기기에 둔다 (다 쓴 뒤에 이름을 바꿔 반쪽 파일이 남지 않게)
static func keep(text: String, hash: String) -> bool:
	DirAccess.make_dir_recursive_absolute(home)
	var f := FileAccess.open(home + DATA + ".new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	var err := f.get_error()
	f.close()
	if err != OK or DirAccess.rename_absolute(home + DATA + ".new", home + DATA) != OK:
		return false
	_write({ "hash": hash, "app": app_version(), "tries": 0 })
	return true


## 켤 때: 지난번에 받아 둔 묶음 → { files, hash } (없거나 못 쓰면 비어 있다). 로비에 닿으면 settled() 가 세던 것을 지운다
static func stored() -> Dictionary:
	var state := _state()
	var hash := str(state.get("hash", ""))
	if hash == "" or not FileAccess.file_exists(home + DATA):
		return {}
	var tries := int(state.get("tries", 0))
	if tries >= MAX_CRASHES:
		refuse(hash, "crash_loop")
		return {}
	var opened := open(FileAccess.get_file_as_string(home + DATA), hash)
	if opened["error"] != "":
		GameLog.info(TAG, "받아 둔 묶음을 버림: %s" % opened["error"])
		drop()
		return {}
	state["tries"] = tries + 1
	_write(state)
	return { "files": opened["files"], "hash": hash }


## 로비까지 잘 왔다
static func settled() -> void:
	var state := _state()
	if int(state.get("tries", 0)) > 0:
		state["tries"] = 0
		_write(state)


static func drop() -> void:
	DirAccess.remove_absolute(home + DATA)
	var state := _state()
	state.erase("hash")
	state.erase("tries")
	_write(state)


## 튕김이나 읽다 난 문제로 거절했던 것을 한 번 더 받아 본다: 서버가 값이 다르다고 막는 동안 하루 종일 아무것도 못 사는 것보다 낫다
static func forgive() -> void:
	var state := _state()
	if str(state.get("why", "")) in ["crash_loop", "load"]:
		state.erase("refused")
		_write(state)


## 이 묶음은 하루 동안 받지 않는다
static func refuse(hash: String, why: String) -> void:
	GameLog.warn(TAG, "묶음 %s 을 쓰지 않음: %s" % [hash.left(12), why])
	drop()
	_write({ "refused": hash, "refused_at": int(Time.get_unix_time_from_system()), "refused_app": app_version(), "why": why })


## 받지 않기로 한 묶음인가 (까닭, 아니면 "")
static func refused(hash: String) -> String:
	var state := _state()
	var fresh := absi(int(Time.get_unix_time_from_system()) - int(state.get("refused_at", 0))) < REFUSE_SEC
	return str(state.get("why", "")) if str(state.get("refused", "")) == hash and str(state.get("refused_app", "")) == app_version() and fresh else ""


static func _state() -> Dictionary:
	var got: Variant = JsonIO.read(home + STATE)["data"] if FileAccess.file_exists(home + STATE) else null
	return got if got is Dictionary else {}


static func _write(state: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(home)
	JsonIO.write(home + STATE, state)
