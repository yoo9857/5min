## PC 테스터 빌드(내보내기 기능 steam + tester — export_presets 「Windows (테스터)」, 스팀 정식판과 같은 게임)만: 첫 실행 때 지원 우편 한 통 (balance tester.mail), 한 번만.
## 폰 빌드 · 개발 실행에는 없다. LocalBackend 가 환영 선물(Profile.ensure_welcome_mail) 바로 뒤에 부른다
class_name TesterGift

const FEATURE := "tester"
## 테스터 빌드인가 (테스트에서 바꿔 본다)
static var enabled := OS.has_feature(FEATURE)


static func ensure(box: Dictionary) -> void:
	if not enabled or bool(box.get("tester", false)):
		return
	box["tester"] = true
	var gift: Dictionary = GameDB.bal("tester.mail", {})
	Profile.add_local_mail("tester", { "key": "mail.tester.title" }, { "key": "mail.tester.body" }, gift)
