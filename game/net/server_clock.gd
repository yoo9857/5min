## 서버의 시계: 기기 시계가 하루 빠르거나 느려도 「오늘」 · 우편 기한 · 이번 주가 서버와 같게. 서버가 알려 준 적이 없으면 (local 모드) 기기 시계 그대로다
class_name ServerClock
extends RefCounted

## 서버 시계 − 이 기기의 시계 (초)
static var skew := 0


static func now() -> int:
	return int(Time.get_unix_time_from_system()) + skew


## 하루 · 한 주를 가르는 시계: 서버의 자정(UTC + backend.day_offset_hours)이 0시가 되게 민 초
static func day_clock() -> int:
	return now() + int(float(GameDB.bal("backend.day_offset_hours", 9)) * 3600.0)


## 서버의 답에 적힌 지금 (ISO). 못 읽으면 알던 값을 그대로 둔다
static func learn(iso: String) -> void:
	var at := ServerReply.unix_of(iso)
	if at > 0:
		skew = at - int(Time.get_unix_time_from_system())
