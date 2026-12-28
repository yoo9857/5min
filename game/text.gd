## 화면 글자 (docs/GLOBAL_OPS.md): 코드는 글자를 직접 쓰지 않고 키로 부른다 → 언어는 data/source/texts.csv 의 열.
## T.t("story.start", ["1-3"]) = 지금 언어의 글자에 값을 끼운 것. 키가 표에 없으면 키를 그대로 보여 주고 한 번 경고한다.
## 예외: 키 없음 → 키 그대로 + 경고 / 값 자리 수가 안 맞음 → 값을 끼우지 않은 글 + 오류 기록 (화면은 멈추지 않는다) /
##   그 언어 칸이 비어 있음 → 영어 → 기본 언어 (GameDB.text_in) / 글꼴에 없는 글자 → 언어별 보조 글꼴 (UiTheme, balance.json fonts).
## T.data("stage", id, "name", 원래 값) = 데이터 표(chapters · stages)의 글자를 언어별로 (표에 없으면 원래 값).
class_name T
extends RefCounted

const TAG := "Text"


static func t(key: String, args: Array = []) -> String:
	var text := str(TranslationServer.translate(key))
	if text == key:
		GameLog.warn_once("text:" + key, TAG, "글자 표에 없는 키 '%s' (data/source/texts.csv)" % key)
		return key
	if args.is_empty():
		return text
	var slots := text.count("%s") + text.count("%d")
	if slots != args.size():
		GameLog.error(TAG, "글자 '%s' 의 값 자리 %d개 ≠ 넘긴 값 %d개 (texts.csv 또는 부르는 코드를 고친다)" % [key, slots, args.size()])
		return text
	return text % args


## 1234567 → "1,234,567"
static func number(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return "-" + out if n < 0 else out


## 시간: 694초 → "11:34", 한 시간이 넘으면 "1:02:05"
static func clock(sec: float) -> String:
	var s := int(maxf(0.0, sec))
	@warning_ignore("integer_division")
	var minutes := s / 60
	@warning_ignore("integer_division")
	var hours := minutes / 60
	return "%d:%02d:%02d" % [hours, minutes % 60, s % 60] if hours > 0 else "%02d:%02d" % [minutes, s % 60]


## 겨루는 기록: 백분의 일초까지 (77000 ms → "01:17.00")
static func clock_ms(ms: float) -> String:
	var hundredths := maxi(0, roundi(ms / 10.0))
	return clock(hundredths / 100.0) + ".%02d" % (hundredths % 100)


static func has(key: String) -> bool:
	return str(TranslationServer.translate(key)) != key


static func data(table: String, id: String, field: String, fallback: String) -> String:
	var key := "%s.%s.%s" % [table, id, field]
	return str(TranslationServer.translate(key)) if has(key) else fallback


## 전투 기록과 보상에는 원래 적 ID를 쓰고 지역 이름만 도감·전투에서 함께 바꾼다.
static func foe(stage_id: String, id: String) -> String:
	var role := GameDB.FROST.role_id(id)
	var name := data("monster", role, "name", str(GameDB.monsters.get(role, {}).get("name", role)))
	if role != id or GameDB.FROST.SETS.has(stage_id):
		return data("pass_foe", GameDB.FROST.species(stage_id,id), "name", name)
	return name
