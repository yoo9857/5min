## 서버의 답(JSON) → 게임이 쓰는 모양: 숫자는 정수로, 빠진 칸은 기본값으로. HttpBackend 가 받은 것을 여기서 다듬어 화면에 준다
class_name ServerReply
extends RefCounted


## 우리 서버의 답은 늘 JSON 묶음이다 (오류도). 아니면 null: 앞에 선 장비의 안내 페이지 · 잘린 답이라 성공도 거절도 아니다 (끊김으로 다룬다)
static func read(raw: PackedByteArray) -> Variant:
	var parsed: Variant = JsonIO.parse(raw.get_string_from_utf8(), "server")["data"]
	return parsed if parsed is Dictionary else null


## 서버의 account → 게임이 쓰는 모양 (빠진 칸은 기본값)
static func account_of(raw: Variant) -> Dictionary:
	var a: Dictionary = raw if raw is Dictionary else {}
	return { "guest": bool(a.get("guest", true)), "providers": strings(a.get("providers", [])), "transfer_code": bool(a.get("transfer_code", false)),
			"available": strings(a.get("available", [])), "merge_ready_at": str(a.get("merge_ready_at")) if a.get("merge_ready_at") is String else "" }


## '합칠까요?' 창의 계정 요약 (JSON 숫자 → 정수, 마지막 접속은 날짜만)
static func summary_of(raw: Variant) -> Dictionary:
	var a: Dictionary = raw if raw is Dictionary else {}
	return { "nickname": str(a.get("nickname", "")), "stars": int(a.get("stars", 0)), "heroes": int(a.get("heroes", 0)), "plays": int(a.get("plays", 0)),
			"paid": bool(a.get("paid", false)), "last_seen": str(a.get("last_seen", "")).left(10) }.merged(GameDB.reward_amounts(a))


static func mails(raw: Array) -> Array:
	return raw.map(func(m: Dictionary) -> Dictionary: return { "id": int(m.get("id", 0)), "kind": str(m.get("kind", "")), "title": m.get("title", {}), "body": m.get("body", {}),
			"tickets": str(m.get("tickets", "")), "items": str(m.get("items", "")),
			"created": unix_of(str(m.get("created_at", ""))), "expires": unix_of(str(m.get("expires_at", ""))), "claimed": bool(m.get("claimed", false)) }.merged(GameDB.reward_amounts(m)))


static func strings(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v: Variant in raw:
			out.append(str(v))
	return out


## 보상 응답 → { error, 재화들, tickets } (JSON 숫자 → 정수)
static func reward(r: Dictionary) -> Dictionary:
	var tickets := {}
	var raw: Variant = r.get("tickets", {})
	if raw is Dictionary:
		for pool: Variant in raw:
			tickets[str(pool)] = int((raw as Dictionary)[pool])
	return { "error": str(r.get("error", "")), "tickets": tickets, "day": int(r.get("day", 0)) }.merged(GameDB.reward_amounts(r))


## "2026-12-14T03:00:00.000Z" → 유닉스 초 (못 읽으면 0)
static func unix_of(iso: String) -> int:
	if iso.length() < 19:
		return 0
	return int(Time.get_unix_time_from_datetime_string(iso.substr(0, 19)))


## 서버 줄을 정해진 모양으로 (모르는 용사 id 는 빈칸 → 화면이 기본 얼굴)
static func rank_line(row: Dictionary) -> Dictionary:
	var hero := str(row.get("class_id", ""))
	return { "rank": int(row.get("rank", 0)), "nickname": str(row.get("nickname", "")), "score": float(row.get("score", 0.0)),
			"tiebreak": float(row.get("tiebreak", 0.0)), "class_id": hero if GameDB.classes.has(hero) else "", "me": bool(row.get("me", false)),
			"ref": str(row.get("ref", "")) }


static func rank_lines(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for row: Variant in raw:
			if row is Dictionary:
				out.append(rank_line(row))
	return out


## GET /v1/ranking 의 답 → 랭킹 창이 쓰는 모양
static func ranking(r: Dictionary) -> Dictionary:
	var me: Variant = null
	if r.get("me") is Dictionary:
		me = rank_line(r["me"])
		if bool((r["me"] as Dictionary).get("hidden", false)):
			(me as Dictionary)["hidden"] = true
	return { "error": str(r.get("error", "")), "board": str(r.get("board", "")), "total": int(r.get("total", 0)), "ends_in": int(r.get("ends_in", 0)),
			"top": rank_lines(r.get("top", [])), "me": me, "around": rank_lines(r.get("around", [])), "last_week": r.get("last_week") }


## 서버가 옛 버전을 가려낼 수 있게 늘 보내는 이름표: "android/1.2.0" (버전 뒤에 붙인 말은 빼고)
static func app_tag() -> String:
	return OS.get_name().to_lower() + "/" + str(ProjectSettings.get_setting("application/config/version", "0")).get_slice(" ", 0)


## 서버가 문을 닫았다는 답인가 → Backend.gate 의 모양 (아니면 {}). 배포 중 Caddy 가 주는 503 은 본문이 없어 여느 끊김이다
static func gate_of(code: int, raw: PackedByteArray) -> Dictionary:
	var parsed: Variant = read(raw) if code in [426, 503] else null
	if parsed == null:
		return {}
	var reply: Dictionary = parsed
	match str(reply.get("error", "")):
		"maintenance":
			return { "kind": Backend.GATE_MAINTENANCE, "until": unix_of(str(reply["until"])) if reply.get("until") is String else 0 }
		"update_required":
			return { "kind": Backend.GATE_UPDATE, "until": 0 }
	return {}


## 언어_글자_나라 에서 나라만: 아이폰의 중국어는 zh_Hans_CN 이라 둘째 칸이 나라가 아니다
static func country_of(locale: String) -> String:
	for part: String in locale.get_slice(".", 0).get_slice("@", 0).split("_").slice(1):
		if part.length() == 2:
			return part.to_upper()
	return ""


## 서버가 거절한 것이 아니라 결과를 모르는 채 끝난 것인가: 끊김 · 요청이 몰려 잠깐 막힘 · 로그인이 풀림. 이긴 판이나 값이 나간 요청을 지우지 않고 같은 request_id 로 다시 보낸다
static func unsure(error: String) -> bool:
	return error in [Backend.ERR_OFFLINE, "rate_limited", "unauthorized", "account_changed"]


## 다시 보내 볼 실패인가: 끊김 · 서버 5xx. 501 = 서버에 아직 없는 기능 (스토어 결제 · 로그인 설정 전) 은 다시 보내도 같으니 아니다
static func transient(result: int, code: int) -> bool:
	return result != HTTPRequest.RESULT_SUCCESS or code == 0 or (code >= 500 and code != 501)
