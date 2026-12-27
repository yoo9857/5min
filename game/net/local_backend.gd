## 폰 안에서 처리하는 Backend (서버 없이): 지금까지의 규칙(Gacha · Enhance · Profile)을 그대로 부르고 서버와 같은 모양으로 돌려준다.
## 개발 · 테스트 · 오프라인 판에서 쓴다. 규칙을 바꾸면 server/src 의 같은 규칙도 바꾼다 (server/test 가 게임 데이터로 확인).
class_name LocalBackend
extends RefCounted

const RaidRules := preload("res://game/net/raid_rules.gd")
const AdRewardRules := preload("res://game/net/ad_reward_rules.gd")
const NicknameRules := preload("res://game/net/nickname_rules.gd")

var _rng := RandomNumberGenerator.new()
var _raid := {}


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
	if not in_gems and not bool(GameDB.bal("shop.test_purchase", true)) and not DevReload.enabled:
		done.call({ "error": Backend.ERR_STORE })
		return
	if bool(row.get("once", false)) and Profile.bought(item_id) > 0:
		done.call({ "error": Backend.ERR_SOLD_OUT })
		return
	if in_gems and Profile.currency("gems") < int(row.get("price", 0)):
		done.call({ "error": Backend.ERR_SHORT })
		return
	done.call({ "error": "" if Profile.grant_purchase(item_id) else Backend.ERR_SOLD_OUT })


## 서버 없이는 산 것을 확인할 곳이 없다
func restore_purchases(done: Callable) -> void:
	done.call({ "error": Backend.ERR_STORE, "count": 0 })


func enhance(pool: String, item: String, done: Callable) -> void:
	var why := Enhance.run(pool, item)
	if why == Enhance.OK:
		Profile.daily_bump("enhance", 1)
	done.call({ "error": why, "level": Enhance.level(pool, item) })


func raise_aura(pool: String, item: String, done: Callable) -> void:
	var why := Aura.run(pool, item)
	done.call({ "error": why, "step": Aura.step(pool, item) })


func start_battle(_stage_id: String, _mode: String, _class_id: String = "") -> void:
	pass


func start_raid(class_id: String, first_side: String, done: Callable) -> void:
	var stage := str(GameDB.bal("boss.unlock_stage", "forest_10"))
	if (Profile.stage_stars(stage) <= 0 and not Profile.dev_mode()) or not GameDB.classes.has(class_id) or not Profile.has("character", class_id):
		done.call({ "error": Backend.ERR_LOCKED, "battle_id": "" })
		return
	var before: Dictionary = Profile.data.get("raid", {})
	var last := str(before.get("last_side", ""))
	if first_side != "" and (first_side != last or first_side not in ["left", "right"]):
		done.call({ "error": "bad_request", "battle_id": "" })
		return
	if first_side == "":
		first_side = "right" if bool(before.get("first_won", false)) and last == "left" else "left"
	var rules: Dictionary = GameDB.bal("boss", {})
	if not bool(rules.get("enabled", false)) or (rules.get("shell_hp", []) as Array).size() != 3 or (rules.get("waves", []) as Array).size() != 3 \
			or int(rules.get("cycle_sec", 0)) != 30 or int(rules.get("rules_version", 0)) <= 0 \
			or int(rules.get("first_coins", -1)) < 0 or int(rules.get("daily_coins", -1)) < 0:
		done.call({ "error": "unavailable", "battle_id": "" })
		return
	var approval := { "error": "", "battle_id": Crypto.new().generate_random_bytes(16).hex_encode(), "start_day": RaidRules.today(),
			"first_side": first_side, "rules_version": int(rules["rules_version"]), "speed_cap": float(GameDB.bal("shop.battle_speed", 2.0)) if Profile.has_perk("speed_x2") else 1.0 }
	var book := before.duplicate(true)
	book["last_side"] = first_side
	Profile.data["raid"] = book
	if not Profile.save_now():
		Profile.data["raid"] = before
		done.call({ "error": "save_failed", "battle_id": "" })
		return
	_raid = approval.duplicate()
	_raid.merge({ "started": Time.get_ticks_msec(), "rules": rules.duplicate(true), "class_id": class_id,
			"deck": Profile.hero_deck(), "owner": Profile.data })
	done.call(approval)


func _report_raid(victory: bool, summary: Dictionary) -> Dictionary:
	var b := RaidRules.report(victory, summary)
	var id := str(b["battle_id"])
	var before: Dictionary = Profile.data.get("raid", {})
	var previous: Dictionary = before.get("receipts", {})
	if previous.has(id):
		var saved: Dictionary = (previous[id] as Dictionary).duplicate()
		saved.erase("until")
		saved.merge({ "error": "", "replayed": true, "battle_id": id })
		return saved
	if id == "" or id != _raid.get("battle_id") or not is_same(Profile.data, _raid.get("owner")):
		return { "error": "not_found" }
	var real_ms := Time.get_ticks_msec() - int(_raid["started"])
	if real_ms > 86400000:
		return { "error": "expired" }
	var need_ms := float(b["elapsed_ms"]) / float(_raid["speed_cap"]) * float(GameDB.bal("backend.battle.time_ratio", 0.9)) - float(GameDB.bal("backend.battle.time_slack_sec", 5)) * 1000
	if (not OS.is_debug_build() and real_ms < need_ms) or not RaidRules.valid(b, _raid["rules"]):
		return { "error": "implausible" }
	var book := before.duplicate(true)
	var receipt := RaidRules.settle(book, _raid, b)
	var receipts: Dictionary = book.get_or_add("receipts", {})
	var now := int(Time.get_unix_time_from_system())
	for key: Variant in receipts.keys():
		if int((receipts[key] as Dictionary).get("until", 0)) < now:
			receipts.erase(key)
	receipts[id] = receipt.duplicate()
	receipts[id]["until"] = now + 86400
	Profile.data["raid"] = book
	var gains := { "coins": int(receipt["reward"]), "gems": int(receipt["gems"]), "claws": int(receipt["claws"]), "scales": int(receipt["scales"]) }
	var purse: Dictionary = (Profile.data["wallet"] as Dictionary).duplicate()
	for key: String in gains:
		Profile.data["wallet"][key] = Profile.currency(key) + int(gains[key])
	if not Profile.save_now():
		Profile.data["raid"] = before
		Profile.data["wallet"] = purse
		return { "error": "save_failed" }
	_raid = {}
	for key: String in gains:
		if int(gains[key]) > 0:
			Profile.currency_changed.emit(key, Profile.currency(key))
	return receipt


func report_battle(stage_id: String, victory: bool, summary: Dictionary, done: Callable) -> void:
	if summary.get("mode") == "boss" or summary.has("raid_battle_id"):
		var result := _report_raid(victory, summary) if stage_id == "" else { "error": "bad_request" }
		result.merge({ "reward": 0, "new_record": false })
		done.call(result)
		return
	var out := { "error": "", "stars": 0, "first_clear": false, "reward": 0, "next": "" }
	if str(summary.get("mode", "")) == EndlessPlan.MODE:
		out.merge(Profile.record_endless(summary), true)
	elif stage_id != "":
		if not Profile.stage_open(stage_id):
			out["error"] = Backend.ERR_LOCKED if GameDB.stages.has(stage_id) else "bad_request"
			done.call(out)
			return
		out.merge(Profile.record_stage(stage_id, victory, StageStars.of(float(summary.get("circle_ratio", 0.0)))), true)
		if bool(out["first_clear"]):
			ClearGift.send(stage_id)
	Profile.record_battle(victory, summary)
	Profile.daily_bump("battle", 1)
	Profile.daily_bump("win", 1 if victory else 0)
	Profile.daily_bump("kills", int(summary.get("kills", 0)))
	Profile.daily_bump("gold", int(summary.get("gold_earned", 0)))
	out["ad_offer"] = _offer_ad(AdRewardRules.base_of(int(summary.get("gold_earned", 0)), int(out.get("reward", 0))))
	done.call(out)


## 광고 보상 장부 (Profile.data.ad_bonus): { day, used, jackpots, offer: { id, base, mult } }. 날이 바뀌면 수만 비운다 (제안은 그 판의 것)
func _ad_book() -> Dictionary:
	var book: Dictionary = Profile.data.get("ad_bonus", {}) if Profile.data.get("ad_bonus") is Dictionary else {}
	var today := RaidRules.today()
	if str(book.get("day", "")) != today:
		book = { "day": today, "used": 0, "jackpots": 0, "offer": book.get("offer", {}) if book.get("offer") is Dictionary else {} }
	return book


## 이번 판의 광고 보상 제안을 만든다 (이전 판의 받지 않은 제안은 사라진다). {} = 제안 없음
func _offer_ad(base: int) -> Dictionary:
	if Edition.steam:
		return {}
	var book := _ad_book().duplicate(true)
	var mult := AdRewardRules.offer_mult(base, int(book["used"]), int(book["jackpots"]), _rng.randf())
	book["offer"] = { "id": Crypto.new().generate_random_bytes(16).hex_encode(), "base": base, "mult": mult } if mult > 0 else {}
	Profile.data["ad_bonus"] = book
	Profile.save_now()
	return (book["offer"] as Dictionary).duplicate()


## 광고를 끝까지 봤다 → 그 판의 제안을 한 번 받는다 { error, bonus, mult }. 이미 받았거나 다른 판이면 claimed, 오늘 다 받았으면 limit
func claim_ad_bonus(offer_id: String, done: Callable) -> void:
	var before: Dictionary = Profile.data.get("ad_bonus", {}) if Profile.data.get("ad_bonus") is Dictionary else {}
	var book := _ad_book().duplicate(true)
	var offer := AdRewardRules.clean_offer(book.get("offer"))
	if offer.is_empty() or offer_id == "" or str(offer["id"]) != offer_id:
		done.call({ "error": AdRewardRules.ERR_CLAIMED, "bonus": 0, "mult": 0 })
		return
	if int(book["used"]) >= int(GameDB.bal("ad_reward.daily_limit", 0)):
		done.call({ "error": AdRewardRules.ERR_LIMIT, "bonus": 0, "mult": 0 })
		return
	var mult := int(offer["mult"])
	var bonus := AdRewardRules.bonus(int(offer["base"]), mult)
	book["offer"] = {}
	book["used"] = int(book["used"]) + 1
	book["jackpots"] = int(book["jackpots"]) + (1 if AdRewardRules.is_jackpot(mult) else 0)
	var coins := Profile.currency("coins")
	Profile.data["ad_bonus"] = book
	Profile.data["wallet"]["coins"] = coins + bonus
	if not Profile.save_now():
		Profile.data["ad_bonus"] = before
		Profile.data["wallet"]["coins"] = coins
		done.call({ "error": "save_failed", "bonus": 0, "mult": 0 })
		return
	Profile.currency_changed.emit("coins", coins + bonus)
	done.call({ "error": "", "bonus": bonus, "mult": mult })


func claim_chest(chapter_id: String, index: int, done: Callable) -> void:
	var coins := Profile.claim_chest(chapter_id, index)
	done.call({ "error": "" if coins > 0 else "locked", "coins": coins })


## 순위는 서버에만 있다 (폰 안 기록은 랭킹 창의 '내 기록')
func ranking(_board: String, _period: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE, "top": [], "me": null, "around": [], "total": 0, "ends_in": 0 })


func report_name(_board: String, _period: String, _ref: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func set_nickname(name_text: String, done: Callable) -> void:
	if NicknameRules.banned(name_text):
		done.call({ "error": Backend.ERR_NICKNAME_BANNED })
		return
	done.call({ "error": "" if Profile.set_nickname(name_text) else "save_failed" })


func sync(done: Callable) -> void:
	Profile.ensure_welcome_mail()
	Aura.retire_weapons()
	TesterGift.ensure(Profile.data["mail"])
	EarlyGift.ensure(Profile.data["mail"])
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
	return { "error": "", "tickets": GameDB.shop_tickets(row) }.merged(GameDB.reward_amounts(row))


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
	Aura.retire_weapons()
	TesterGift.ensure(Profile.data["mail"])
	EarlyGift.ensure(Profile.data["mail"])
	done.call({ "error": "", "mails": Profile.local_mails() })


func claim_mail(mail_id: int, done: Callable) -> void:
	done.call(_dressed(Profile.claim_local_mail(mail_id)))


func claim_all_mail(done: Callable) -> void:
	done.call(_dressed(Profile.claim_all_local_mail()))


## 우편으로 날개를 받았으면 지도 위 용사에게 바로 단다
func _dressed(got: Dictionary) -> Dictionary:
	if str(got.get("items", "")).contains(HeroWings.POOL + ":"):
		Events.wings_changed.emit(HeroWings.worn())
	return got


## 친구 초대는 다른 사람의 코드가 있어야 해서 서버가 꼭 필요하다
func invite_info(done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


func redeem_invite(_code: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })


## 쿠폰과 보상은 서버 DB 에만 있다 (게임 파일에 코드를 두지 않는다)
func redeem_coupon(_code: String, done: Callable) -> void:
	done.call({ "error": Backend.ERR_OFFLINE })

