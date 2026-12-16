## 폰 안에서 처리하는 Backend (서버 없이): 지금까지의 규칙(Gacha · Enhance · Profile)을 그대로 부르고 서버와 같은 모양으로 돌려준다.
## 개발 · 테스트 · 오프라인 판에서 쓴다. 규칙을 바꾸면 server/src 의 같은 규칙도 바꾼다 (server/test 가 게임 데이터로 확인).
class_name LocalBackend
extends RefCounted

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func pull(pool: String, count: int, done: Callable) -> void:
	var result := Gacha.pull(pool, count, _rng)
	var error := str(result["error"])
	if error == "":
		Profile.daily_bump("pull", count)
	done.call({ "error": Backend.ERR_SHORT if error == Gacha.ERR_SHORT else error, "items": result["items"], "free": result["free"] })


func buy(item_id: String, done: Callable) -> void:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	if row.is_empty():
		done.call({ "error": "not_found" })
		return
	var in_gems := str(row.get("pay", "krw")) == "gems"
	if not in_gems and not bool(GameDB.bal("shop.test_purchase", true)):
		done.call({ "error": Backend.ERR_STORE })
		return
	if bool(row.get("once", false)) and Profile.bought(item_id) > 0:
		done.call({ "error": Backend.ERR_SOLD_OUT })
		return
	if in_gems and Profile.currency("gems") < int(row.get("price", 0)):
		done.call({ "error": Backend.ERR_SHORT })
		return
	done.call({ "error": "" if Profile.grant_purchase(item_id) else Backend.ERR_SOLD_OUT })


func enhance(pool: String, item: String, done: Callable) -> void:
	var why := Enhance.run(pool, item)
	if why == Enhance.OK:
		Profile.daily_bump("enhance", 1)
	done.call({ "error": why, "level": Enhance.level(pool, item) })


func start_battle(_stage_id: String, _mode: String) -> void:
	pass


func report_battle(stage_id: String, victory: bool, summary: Dictionary, done: Callable) -> void:
	var out := { "error": "", "stars": 0, "first_clear": false, "reward": 0, "next": "" }
	if str(summary.get("mode", "")) == EndlessPlan.MODE:
		out.merge(Profile.record_endless(summary), true)
	elif stage_id != "":
		out.merge(Profile.record_stage(stage_id, victory, Battle.stars_for(float(summary.get("circle_ratio", 0.0)))), true)
	Profile.record_battle(victory, summary)
	Profile.daily_bump("battle", 1)
	Profile.daily_bump("win", 1 if victory else 0)
	Profile.daily_bump("kills", int(summary.get("kills", 0)))
	Profile.daily_bump("gold", int(summary.get("gold_earned", 0)))
	done.call(out)


func claim_chest(chapter_id: String, index: int, done: Callable) -> void:
	var coins := Profile.claim_chest(chapter_id, index)
	done.call({ "error": "" if coins > 0 else "locked", "coins": coins })


func ranking(_board: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE, "top": [], "me": null })


func set_nickname(name_text: String, done: Callable) -> void:
	Profile.set_nickname(name_text)
	done.call({ "error": "" })


func sync(done: Callable) -> void:
	Profile.ensure_welcome_mail()
	done.call({ "error": "" })


func delete_account(done: Callable) -> void:
	Profile.wipe()
	done.call({ "error": "" })


## 계정 잇기는 서버가 있어야 한다 (폰 안에서는 옮길 곳이 없다)
func account_info(done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE, "account": {} })


func link_account(_provider: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func resolve_account(_ticket: String, _choice: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func unlink_account(_provider: String, _force: bool, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func make_transfer_code(done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func use_transfer_code(_code: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func claim_attendance(done: Callable) -> void:
	var at := Profile.attendance_next()
	var row := Profile.claim_attendance()
	if row.is_empty():
		done.call({ "error": Backend.ERR_ALREADY })
		return
	Profile.daily_bump("attendance", 1)
	done.call({ "error": "", "day": at + 1, "coins": int(row.get("coins", 0)), "gems": int(row.get("gems", 0)), "tickets": GameDB.shop_tickets(row) })


func claim_daily(mission_id: String, done: Callable) -> void:
	var claimed := Profile.daily_claimed(mission_id)
	var row := Profile.claim_daily(mission_id)
	if row.is_empty():
		done.call({ "error": Backend.ERR_ALREADY if claimed else Backend.ERR_NOT_DONE })
		return
	done.call(_reward(row))


func claim_daily_chest(index: int, done: Callable) -> void:
	var claimed := Profile.daily_chest_claimed(index)
	var chest := Profile.claim_daily_chest(index)
	if chest.is_empty():
		done.call({ "error": Backend.ERR_ALREADY if claimed else Backend.ERR_LOCKED })
		return
	done.call(_reward(chest))


static func _reward(row: Dictionary) -> Dictionary:
	return { "error": "", "coins": int(row.get("coins", 0)), "gems": int(row.get("gems", 0)), "tickets": GameDB.shop_tickets(row) }


func claim_event_mission(event_id: String, mission_id: String, done: Callable) -> void:
	if not Profile.event_is_open(event_id):
		done.call({ "error": Backend.ERR_CLOSED })
		return
	var claimed := Profile.event_mission_claimed(event_id, mission_id)
	var row := Profile.claim_event_mission(event_id, mission_id)
	if row.is_empty():
		done.call({ "error": Backend.ERR_ALREADY if claimed else Backend.ERR_NOT_DONE })
		return
	done.call(_reward(row))


func claim_event_login(event_id: String, done: Callable) -> void:
	if not Profile.event_is_open(event_id):
		done.call({ "error": Backend.ERR_CLOSED })
		return
	var day := Profile.event_login_count(event_id) + 1
	var row := Profile.claim_event_login(event_id)
	if row.is_empty():
		done.call({ "error": Backend.ERR_ALREADY })
		return
	var out := _reward(row)
	out["day"] = day
	done.call(out)


func mail_list(done: Callable) -> void:
	Profile.ensure_welcome_mail()
	done.call({ "error": "", "mails": Profile.local_mails() })


func claim_mail(mail_id: int, done: Callable) -> void:
	done.call(Profile.claim_local_mail(mail_id))


func claim_all_mail(done: Callable) -> void:
	done.call(Profile.claim_all_local_mail())


## 친구 초대는 다른 사람의 코드가 있어야 해서 서버가 꼭 필요하다
func invite_info(done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func redeem_invite(_code: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })

