## 얼리 억세스 특전: 스팀 정식판(체험판 아님)에서 세이브마다 우편 한 통 (balance early_access.mail — 붉은 보석 + 황금 날개), 한 번만.
## early_access.on 을 끄면 그 뒤에 처음 켠 사람에게는 가지 않는다 (이미 받은 사람 것은 그대로). LocalBackend 가 환영 선물 바로 뒤에 부른다.
## 테스터 빌드에는 없다: 기본 시작에 테스터 선물만 준다 (사용자 2026-12-25)
class_name EarlyGift

const KIND := "early"


static func ensure(box: Dictionary) -> void:
	var plan: Dictionary = GameDB.bal("early_access", {})
	if not Edition.steam or Edition.demo or TesterGift.enabled or not bool(plan.get("on", false)) or bool(box.get(KIND, false)):
		return
	box[KIND] = true
	Profile.add_local_mail(KIND, { "key": "mail.early.title" }, { "key": "mail.early.body" }, plan.get("mail", {}))
