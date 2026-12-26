## 글을 치는 칸. 한글 · 일본어 · 중국어의 마지막 글자는 엔진이 '조합 중'으로 따로 들고 있어 text 에 없고, 칸을 떠날 때에야 text_changed 없이 들어간다.
## 그래서 그냥 LineEdit 는 마지막 글자가 빠진 채 저장되거나, 한 글자만 치면 바뀐 줄을 모른다. 이 칸은 조합 중인 글자까지 typed 로 알리고, 떠날 때 들어간 글자도 text_changed 로 알린다.
## 친 글을 쓰는 쪽은 text 를 읽기 전에 settle() 을 부른다.
extends LineEdit

## 조합 중인 글자까지 지금 보이는 글 (알리기만 한다: 이때 text 를 고쳐 쓰면 조합이 겹친다)
signal typed(whole: String)

## 두벌식 자판의 글쇠: 초성 · 중성 · 종성 (유니코드 순서), 홀로 선 낱자 (ㄱ ~ ㅣ)
const LEADS := "r R s e E f a q Q t T d w W c z x v g"
const VOWELS := "k o i O j p u P h hk ho hl y n nj np nl b m ml l"
const TAILS := " r R rt s sw sg e f fr fa fq ft fx fv fg a q qt t T d w c z x v g"
const JAMO := "r R rt s sw sg e E f fr fa fq ft fx fv fg a q Q qt t T d w W c z x v g " + VOWELS
const SYLLABLES := 11172

var _told := ""


func _init() -> void:
	clear_button_enabled = true
	text_changed.connect(func(now: String) -> void:
		_told = now
		typed.emit(now))
	editing_toggled.connect(_on_editing)


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_IME_UPDATE and is_editing():
		typed.emit(whole())


## 칸을 떠나며 조합 중이던 글자를 글에 넣는다. 돌려주는 것 = 친 글 전부
func settle() -> String:
	release_focus()
	return text


## 지금 보이는 글: 조합 중인 글자는 커서 자리에
func whole() -> String:
	return text.insert(caret_column, DisplayServer.ime_get_text()) if has_ime_text() else text


func _on_editing(on: bool) -> void:
	if on:
		_told = text
	elif text != _told:
		text_changed.emit(text)


## 올라온 글자판의 높이를 of 의 단위로. 글자판이 없는 PC 는 0 (물어보기만 해도 엔진이 경고를 적는다)
static func keyboard(of: Control) -> float:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	return DisplayServer.virtual_keyboard_get_height() / maxf(0.01, of.get_screen_transform().get_scale().y)


## 한글 자판인 채로 친 영문을 되살린다: 뮻 → abc (코드 칸에서만 쓴다)
static func keys(raw: String) -> String:
	var out := ""
	for letter: String in raw:
		var point := letter.unicode_at(0)
		var place := point - 0xac00
		if place >= 0 and place < SYLLABLES:
			out += LEADS.get_slice(" ", floori(place / 588.0)) + VOWELS.get_slice(" ", floori((place % 588) / 28.0)) + TAILS.get_slice(" ", place % 28)
		elif point >= 0x3131 and point <= 0x3163:
			out += JAMO.get_slice(" ", point - 0x3131)
		else:
			out += letter
	return out
