## 닉네임 금칙어 (balance.json nickname). 랭킹 · 친구 초대에서 다른 사람에게 보이는 이름이라 저장 전에 막는다.
## 정하는 것은 서버(server/src/ranking.ts nicknameBanned)고, 여기는 같은 정리 규칙으로 미리 알려 준다 (local 모드는 이것이 전부).
extends RefCounted

## 비교 전에 빼는 글자: 빈칸 · 기호 · 숫자 · 보이지 않는 글자 (서버 STRIP 과 같다). 샵(35)과 역슬래시(92)는 key() 가 chr 로 더한다
const STRIP := " \t\n\r!\"$%&'()*+,-./:;<=>?@[]^_`{|}~·・\u3000\u200b\u200c\u200d\u2060\ufeff0123456789"


## 금칙어와 견줄 모양: 전각 영문 → 반각, 소문자, STRIP 글자 빼기
static func key(name_text: String) -> String:
	var out := ""
	var strip := STRIP + String.chr(35) + String.chr(92)
	for i: int in name_text.length():
		var code := name_text.unicode_at(i)
		if code >= 0xff01 and code <= 0xff5e:
			code -= 0xfee0
		var ch := String.chr(code).to_lower()
		if not strip.contains(ch):
			out += ch
	return out


## banned 의 말이 들어 있거나, 정리한 이름 전체가 reserved 와 같으면 쓸 수 없다
static func banned(name_text: String) -> bool:
	var name_key := key(name_text)
	if name_key.is_empty():
		return false
	for word: Variant in GameDB.bal("nickname.reserved", []):
		if key(str(word)) == name_key:
			return true
	for word: Variant in GameDB.bal("nickname.banned", []):
		var word_key := key(str(word))
		if not word_key.is_empty() and name_key.contains(word_key):
			return true
	return false
