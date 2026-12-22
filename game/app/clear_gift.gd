## 스테이지를 처음 깬 축하 선물 (balance story.clear_gifts): 우편 한 통, 스테이지마다 한 번. 모든 기기 · 모두에게 가고 스토어 리뷰와 엮지 않는다 (ReviewPrompt).
## local 은 LocalBackend 가 결과를 적은 뒤 부르고, http 는 서버가 같은 표로 보낸다 (server/src/app.ts /v1/battle/report)
class_name ClearGift


## 이 스테이지의 선물 ({} = 없음)
static func of(stage_id: String) -> Dictionary:
	return (GameDB.bal("story.clear_gifts", {}) as Dictionary).get(stage_id, {})


## 이 기기의 우편함으로 보낸다 (이미 보냈으면 아무 일도 없다 — 이야기를 처음부터 다시 해도)
static func send(stage_id: String) -> void:
	var gift := of(stage_id)
	var box: Dictionary = Profile.data["mail"]
	var sent: Array = box.get("clear_gifts", [])
	if gift.is_empty() or stage_id in sent:
		return
	sent.append(stage_id)
	box["clear_gifts"] = sent
	var code: Array = [GameDB.stage_code(stage_id)]
	Profile.add_local_mail("clear", { "key": "mail.clear.title", "args": code }, { "key": "mail.clear.body", "args": code }, gift)
