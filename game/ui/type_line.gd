## 글을 치는 칸. 한글 · 일본어 · 중국어의 마지막 글자는 엔진이 '조합 중'으로 따로 들고 있어 text 에 없고, 칸을 떠날 때에야 text_changed 없이 들어간다.
## 그래서 그냥 LineEdit 는 마지막 글자가 빠진 채 저장되거나, 한 글자만 치면 바뀐 줄을 모른다. 이 칸은 조합 중인 글자까지 typed 로 알리고, 떠날 때 들어간 글자도 text_changed 로 알린다.
## 친 글을 쓰는 쪽은 text 를 읽기 전에 settle() 을 부른다.
## Godot 4.7.2 의 윈도우판은 새 한글 입력기가 다 만든 글자를 잃어버려 '닉네임'이 '임'만 남는다 (godot#123269, 4.8 에서 고침). 그 판에서는 조합이 넘어간 자취를 보고 이 칸이 되살린다.
extends LineEdit

## 조합 중인 글자까지 지금 보이는 글 (알리기만 한다: 이때 text 를 고쳐 쓰면 조합이 겹친다)
signal typed(whole: String)

## 두벌식 자판의 글쇠: 초성 · 중성 · 종성 (유니코드 순서), 홀로 선 낱자 (ㄱ ~ ㅣ)
const LEADS := "r R s e E f a q Q t T d w W c z x v g"
const VOWELS := "k o i O j p u P h hk ho hl y n nj np nl b m ml l"
const TAILS := " r R rt s sw sg e f fr fa fq ft fx fv fg a q qt t T d w c z x v g"
const JAMO := "r R rt s sw sg e E f fr fa fq ft fx fv fg a q Q qt t T d w W c z x v g " + VOWELS
const SYLLABLES := 11172
const FIRST := 0xac00
## 이 판부터는 엔진이 잃어버리지 않는다
const MENDED := 0x040800

## 글자를 되살려야 하는 엔진인가
var leaky := OS.get_name() == "Windows" and int(Engine.get_version_info()["hex"]) < MENDED

var _told := ""
## 지금 조합 중인 글자 · 방금 끝난 조합 · 이 칸이 되살려 넣은 글자 (엔진이 잃지 않고 보냈으면 두 번 들어가지 않게 받지 않는다)
var _live := ""
var _ended := ""
var _saved := ""
## _ended · _saved 가 생긴 프레임: 한 글쇠의 일은 한 프레임 안에 다 온다
var _ended_at := -1
var _saved_at := -1


func _init() -> void:
	clear_button_enabled = true
	text_changed.connect(func(now: String) -> void:
		_told = now
		typed.emit(now))
	editing_toggled.connect(_on_editing)
	text_change_rejected.connect(func(_over: String) -> void: _tell_keyboard.call_deferred())


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_IME_UPDATE and is_editing():
		compose(DisplayServer.ime_get_text())
		typed.emit(whole())


func _gui_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _saved == "" or key.unicode != _saved.unicode_at(0):
		return
	if Engine.get_process_frames() - _saved_at <= 1:
		_saved = _saved.substr(1)
		accept_event()


## 입력기의 조합 글자가 now 로 바뀌었다. 새 한글 입력기는 [닉] → [] → [ㄴ] 처럼 끝내고 바로 새로 시작하는데, 그 사이의 '닉'을 엔진이 잃는다 → 여기서 넣는다
## 비운 채로 끝나면 (빈칸 · 엔터 · 지우기) 엔진이 제대로 보내므로 손대지 않는다
func compose(now: String) -> void:
	var frame := Engine.get_process_frames()
	if now == "":
		if _live != "":
			_ended = _live
			_ended_at = frame
		_live = ""
		return
	var over := _live == "" and _ended != "" and _ended_at == frame
	var done := passed(_ended if over else _live, now, over) if leaky else ""
	_live = now
	_ended = ""
	if done == "":
		return
	insert_text_at_caret(done)
	_saved = (_saved if _saved_at == frame else "") + done
	_saved_at = frame
	(func() -> void: text_changed.emit(text)).call_deferred()


## 친 글을 게임이 고쳐 쓴다 (코드 칸: 소문자 → 대문자, 한글 자판 → 영문). text 에 바로 쓰면 아이폰의 글자판은 모른 채 옛 글에서 이어 가 글자가 겹친다 (ㅁㅠㅊ → AABC)
func rewrite(now: String, caret: int) -> void:
	text = now
	caret_column = clampi(caret, 0, now.length())
	_tell_keyboard()


## 아이폰의 글자판은 제 글과 견주어 달라진 만큼만 보낸다 → 이 칸의 글이 달라졌으면 다시 알려 준다
func _tell_keyboard() -> void:
	if FrameRate.apple and is_editing() and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(text, get_global_rect(), virtual_keyboard_type as DisplayServer.VirtualKeyboardType, max_length, caret_column)


## 영문과 숫자만 받는 칸: 폰에서 영문 자판이 먼저 뜨게 한다
func take_code() -> void:
	virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS


## 칸을 떠나며 조합 중이던 글자를 글에 넣는다. 돌려주는 것 = 친 글 전부
func settle() -> String:
	release_focus()
	return text


## 지금 보이는 글: 조합 중인 글자는 커서 자리에
func whole() -> String:
	return text.insert(caret_column, DisplayServer.ime_get_text()) if has_ime_text() else text


func _on_editing(on: bool) -> void:
	_live = ""
	_ended = ""
	_saved = ""
	if on:
		_told = text
	elif text != _told:
		text_changed.emit(text)


## 올라온 글자판의 높이를 of 의 단위로. 글자판이 없는 PC 는 0 (물어보기만 해도 엔진이 경고를 적는다)
static func keyboard(of: Control) -> float:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	return DisplayServer.virtual_keyboard_get_height() / maxf(0.01, of.get_screen_transform().get_scale().y)


## 조합 중이던 was 가 now 로 바뀔 때 글에 들어가야 하는 글자: 닉 → ㄴ 이면 닉, 넹 → 이 면 네. 낱자를 더하거나 지운 것이면 없다
## over = was 의 조합이 끝난 것이 확실하다 (ㅋ → ㅋ 처럼 같은 낱자를 이어 쳐도 앞의 것이 남는다)
static func passed(was: String, now: String, over := false) -> String:
	var old := keys(was)
	var new := keys(now)
	if old == "" or new == "" or (not over and new.begins_with(old)):
		return ""
	var place := was.unicode_at(was.length() - 1) - FIRST
	var tail := TAILS.get_slice(" ", place % 28) if place >= 0 and place < SYLLABLES else ""
	if not over and old.begins_with(new) and (tail == "" or new.length() > 1):
		return ""
	if tail != "" and new.length() > 1 and new[0] == tail.right(1):
		return was.left(-1) + char(FIRST + place - place % 28 + TAILS.split(" ").find(tail.left(-1)))
	return was


## 한글 자판인 채로 친 영문을 되살린다: 뮻 → abc (코드 칸에서만 쓴다)
static func keys(raw: String) -> String:
	var out := ""
	for letter: String in raw:
		var point := letter.unicode_at(0)
		var place := point - FIRST
		if place >= 0 and place < SYLLABLES:
			out += LEADS.get_slice(" ", floori(place / 588.0)) + VOWELS.get_slice(" ", floori((place % 588) / 28.0)) + TAILS.get_slice(" ", place % 28)
		elif point >= 0x3131 and point <= 0x3163:
			out += JAMO.get_slice(" ", point - 0x3131)
		else:
			out += letter
	return out
