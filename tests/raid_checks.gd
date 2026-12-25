## 잿불룡. 실제 설정으로 한 회차의 경계, 3단계 전환, 마지막 틱과 정산 본문을 검증한다.
extends RefCounted

const Rules := preload("res://game/net/raid_rules.gd")
var _check: Callable
var _cfg: Dictionary
var _duration: float


func run(check: Callable) -> void:
	_check = check
	_cfg = GameDB.bal("boss", {})
	_duration = float(GameDB.bal("boss.duration_sec", 0))
	_plates()
	_patterns()
	_boundaries()
	_salvos()
	_ranges()
	_interrupt()
	_fixed_steps()
	_deadline()
	_rewards()


func _clock(right := false) -> RaidTimeline:
	return RaidTimeline.new(_cfg, _duration, right)


func _plates() -> void:
	var clock := _clock()
	var contacts := []
	var impacts := []
	clock.attuned.connect(func(side: int) -> void: contacts.append(side))
	clock.impact.connect(func(stone: float, hero: float) -> void: impacts.append([stone, hero]))
	var edge := clock.pads[0] + Vector2.RIGHT * 1.25
	clock.advance(4.0, edge)
	clock.advance(0.399, edge)
	_check.call(contacts.is_empty() and is_equal_approx(clock.hold, 0.399) and clock.hit(9999) == 0, "레이드: 예고 시간 제외, 0.399초 미확정, 잠긴 껍질 보호")
	clock.advance(0.001, edge + Vector2.RIGHT * 0.001)
	_check.call(clock.hold == 0.0 and contacts.is_empty(), "레이드: 종판 밖으로 나가면 미완료 시간 초기화")
	clock.advance(7.2, clock.pads[1])
	clock.advance(0.4, edge)
	clock.advance(0.01, edge)
	_check.call(contacts == [0] and clock.target() == -1, "레이드: 잘못 밟아도 재시도, 정확히 12초에 반경 경계에서 한 번 확정")
	clock.advance(3.0, clock.pads[0] + Vector2.RIGHT * 3.3)
	_check.call(impacts == [[0.0, 24.0]] and clock.echoes == 1 and clock.rounds[0].pads_ms == [12000],
			"레이드: 3.3칸 경계는 피격, 이탈과 별개로 반사 성공")
	_check.call(clock.hit(100.0) == 150.0 and clock.hit(NAN) == 0 and clock.hit(INF) == 0, "레이드: 노출 피해 1.5배, 비정상 수치 무시")
	clock.advance(25.0 - clock.time, Vector2.ZERO)
	_check.call(clock.hit(100.0) == 50.0, "레이드: 정확히 25초에 도착한 공격은 0.5배")
	clock.advance(5.0, Vector2.ZERO)
	_check.call(clock.hit(100.0) == 50.0 and clock.verdict(1, 1) == "" and clock.hit(100.0) == 0, "레이드: 30초 타격 뒤 판정이 닫히면 추가 타격 차단")
	clock.next_round()
	var shells: Array = GameDB.bal("boss.shell_hp", [])
	var whole := float(shells[0]) + float(shells[1]) + float(shells[2])
	_check.call(clock.hp == whole - 250.0 and clock.floor_hp == whole - float(shells[0]) and clock.first == 1 and not clock.open(),
			"레이드: 다음 회차에 피해 유지, 같은 껍질의 반대 종판")
	clock = _clock()
	impacts.clear()
	clock.impact.connect(func(stone: float, hero: float) -> void: impacts.append([stone, hero]))
	clock.advance(11.601, Vector2.ZERO)
	clock.advance(3.5, clock.pads[0])
	clock.advance(30.0, Vector2.ZERO)
	clock.next_round()
	clock.advance(15.0, Vector2.ZERO)
	_check.call(impacts == [[0.0, 0.0], [240.0, 0.0]] and clock.echoes == 0 and not clock.open(),
			"레이드: 지연 프레임도 12초 직전 0.399초만 인정, 첫 실패 면제·이후 240 피해")


func _reflect(clock: RaidTimeline) -> void:
	clock.advance(4.4, clock.pads[clock.first])
	if clock.required() == 2:
		clock.advance(2.0, Vector2.ZERO)
		clock.advance(0.4, clock.pads[1 - clock.first])
	clock.advance(15.0 - clock.time, Vector2.ZERO)


func _break_and_next(clock: RaidTimeline) -> void:
	_reflect(clock)
	clock.hit(99999.0)
	clock.advance(15.0, Vector2.ZERO)
	clock.next_round()


func _patterns() -> void:
	var clock := _clock(true)
	var sweeps := []
	clock.sweep.connect(func(hurt: float) -> void: sweeps.append(hurt))
	_check.call(clock.first == 1 and clock.entries()[0].gate == "northeast" and _wave_size(clock, 1) == 4, "레이드 Ⅰ: 오른쪽부터 재도전, 1시 관문 4마리")
	_reflect(clock)
	_check.call(clock.hit(99999) == int(GameDB.bal("boss.shell_hp", [])[0]) and clock.hit(1) == 0 and clock.broken and clock.rounds[0].broken, "레이드: 초과 피해 제거, 한 회차 한 겹")
	clock.advance(15.0, Vector2.ZERO)
	clock.next_round()
	_check.call(clock.phase == 2 and clock.first == 1 and clock.entries()[0].gate == "northwest" and _wave_size(clock, 1) == 6,
			"레이드 Ⅱ: 주 관문 반대쪽 종판, 11시 관문 6마리 예고 한 번")
	_reflect(clock)
	clock.advance(13.0, Vector2(-0.6, 0))
	clock.advance(2.0, Vector2(1.0, 0))
	clock.next_round()
	_break_and_next(clock)
	_check.call(sweeps == [28.0], "레이드 Ⅱ: 중앙 너머 0.6칸까지 피격, 한 번만 발동, 파괴 후 취소")
	sweeps.clear()
	_check.call(clock.phase == 3 and clock.first == 0 and clock.required() == 2 and _wave_size(clock, 2) == 8,
			"레이드 Ⅲ: 두 종판과 양쪽 관문 8마리, 관문별 예고 한 번")
	var impacts := []
	clock.impact.connect(func(stone: float, hero: float) -> void: impacts.append([stone, hero]))
	clock.advance(5.0, clock.pads[1])
	clock.advance(0.4, clock.pads[0])
	clock.advance(0.3, clock.pads[1])
	clock.advance(0.2, clock.pads[0])
	_check.call(clock.locked == [0] and clock.target() == 1 and clock.hold == 0.0, "레이드 Ⅲ: 두 번째 판 이탈 시 첫 판 유지")
	clock.advance(15.0 - clock.time, clock.pads[0])
	_check.call(impacts == [[120.0, 24.0]] and clock.hit(1000) == 0, "레이드 Ⅲ: 한 판만 확정하면 반감 피해, 첫 판 폭발, 가슴 닫힘")
	clock.advance(15.0, Vector2(1.701, 0))
	clock.next_round()
	_reflect(clock)
	_check.call(sweeps == [0.0] and clock.locked == [1, 0] and clock.open() and clock.echoes == 4,
			"레이드 Ⅲ: 반대편 1.701칸에서 회피와 다음 회차 역순 반사")


func _boundaries() -> void:
	for right: bool in [false, true]:
		var blasts := []
		var sweeps := []
		var outward := Vector2.RIGHT if right else Vector2.LEFT
		for offset: float in [0.0, 0.001]:
			var clock := _clock(right)
			_break_and_next(clock)
			clock.impact.connect(func(_stone: float, hero: float) -> void: blasts.append(hero))
			clock.sweep.connect(func(damage: float) -> void: sweeps.append(damage))
			var pad := clock.pads[clock.first]
			clock.advance(4.4, pad)
			clock.advance(10.6, pad + outward * (4.1 + offset))
			clock.advance(12.999, Vector2.ZERO)
			clock.advance(0.001, -outward * (0.6 + offset))
			clock.advance(2.0, Vector2.ZERO)
		var side := "오른쪽" if right else "왼쪽"
		_check.call(blasts == [24.0, 0.0], "레이드 Ⅱ: %s 발판 바깥쪽 4.1칸은 피격, 4.101칸은 회피" % side)
		_check.call(sweeps == [28.0, 0.0], "레이드: %s 쓸어내기 28초에 중앙 너머 0.6칸은 피격, 0.601칸은 회피" % side)
		var third := _clock(right)
		_break_and_next(third)
		_break_and_next(third)
		var first := third.pads[third.first]
		var second := third.pads[1-third.first]
		var midpoint := (first+second)*0.5
		third.advance(4.4, first)
		third.advance(2.4, second)
		blasts.clear()
		third.impact.connect(func(_stone: float, hero: float) -> void: blasts.append(hero))
		third.advance(8.2, midpoint)
		_check.call(third.reflected and blasts == [24.0] and third.blast_hits(first + outward*4.6)
				and not third.blast_hits(first + outward*4.601), "레이드 Ⅲ: %s부터 두 판, 4.6칸 경계 포함, 겹쳐도 피해 1회" % side)
		_check.call(third.blast_hits(midpoint + Vector2.UP*2.2) and not third.blast_hits(midpoint + Vector2.UP*2.4)
				and not third.blast_hits(midpoint + Vector2.DOWN*2.4), "레이드 Ⅲ: 발판 사이에서 용이나 나무 쪽으로 이탈")
		_check.call(third.sweep_hits(-outward*1.7) and not third.sweep_hits(-outward*1.701),
				"레이드 Ⅲ: %s 쓸어내기는 중앙 너머 1.7칸까지" % side)


func _wave_size(clock: RaidTimeline, expected_gates: int) -> int:
	var warned := {}
	var count := 0
	for entry: Dictionary in clock.entries():
		if not GameDB.monsters.has(entry.monster) or float(entry.start) < clock.elapsed or float(entry.end) > clock.elapsed + 30.0:
			return -1
		if not entry.silent:
			if warned.has(entry.gate):
				return -1
			warned[entry.gate] = true
		count += int(entry.count) * roundi((entry.end - entry.start) / float(entry.interval))
	return count if warned.size() == expected_gates else -1


func _salvos() -> void:
	for level: int in [1, 2, 3]:
		var entries: Array = _cfg.salvo.rounds[level - 1]
		var prev := 0.0
		var readable := true
		var max_gap := 0.0
		for row: Array in entries:
			var hit := float(row[1])
			var warning := hit - float(row[2])
			if prev < _cfg.echo_sec and hit > _cfg.echo_sec:
				max_gap = maxf(max_gap, float(_cfg.echo_sec) - prev)
				prev = float(_cfg.echo_sec)
			readable = readable and warning >= prev + RaidTimeline.Salvo.TAIL and float(row[2]) >= 1.5
			readable = readable and (hit < _cfg.lock_sec or warning > _cfg.echo_sec)
			max_gap = maxf(max_gap, hit - prev)
			prev = hit
		if level > 1:
			readable = readable and prev < _cfg.fade_sec
			max_gap = maxf(max_gap, float(_cfg.sweep_sec) - prev)
		_check.call(readable and max_gap < 4.3, "레이드 연격 %d단계: 전조 1.5초 이상, 앞 타격 잔광과 다음 예고 분리, 발판 잠금과 반사 구간 확보" % level)
		for step: float in [1.0/60.0, 2.0/30.0, 30.0]:
			var clock := _clock()
			for i: int in level - 1:
				_break_and_next(clock)
			var rows := []
			clock.salvo.struck.connect(func(kind: String, _p: Vector2, _damage: float) -> void: rows.append(kind))
			clock.impact.connect(func(_s: float, _h: float) -> void: rows.append("echo"))
			clock.sweep.connect(func(_h: float) -> void: rows.append("sweep"))
			for i: int in ceili(30.0 / step):
				clock.advance(step, Vector2.ZERO)
			var expected := []
			for row: Array in entries:
				if float(row[1]) > float(_cfg.echo_sec) and not "echo" in expected:
					expected.append("echo")
				expected.append(row[0])
			if level > 1:
				expected.append("sweep")
			_check.call(rows == expected and rows.size() == 5 + 2 * level and clock.salvo.current == null,
					"레이드 연격 %d단계: %.4f초 틱에서도 %d회가 순서대로 한 번씩만 발동" % [level, step, expected.size()])


func _ranges() -> void:
	var clock := _clock()
	var damage := []
	clock.salvo.struck.connect(func(_k: String, _p: Vector2, amount: float) -> void: damage.append(amount))
	clock.advance(1.15, Vector2(1, 0))
	var meteor := clock.salvo.current
	clock.advance(2.08, Vector2(-5, 0))
	_check.call(meteor != null and meteor.origin == Vector2.RIGHT and damage.is_empty(), "레이드 연격: 예고 시점에 불비 조준 고정, 이동 중 미리 맞지 않음")
	clock.advance(0.02, Vector2(-5, 0))
	clock.advance(0.1, Vector2.RIGHT)
	_check.call(damage == [0.0] and meteor.fired, "레이드 연격: 판정 순간 회피하고 잔광에 다시 들어가도 무피해")
	clock.advance(4.0, Vector2.ZERO)
	clock.advance(0.01, Vector2.ZERO)
	_check.call(damage == [0.0, 16.0], "레이드 연격: 고정된 발톱의 중앙 타격 한 번")
	var storm := clock.salvo
	storm.begin(_cfg, 3, 0, 1)
	var rake := storm._make("rake", 1.0, 1.0)
	_check.call(rake.contains(Vector2(rake.width, 1)) and not rake.contains(Vector2(rake.spacing*0.5, 0))
			and rake.contains(Vector2(-rake.spacing, 0)) and rake.contains(Vector2(rake.spacing, 7)),
			"레이드 연격: 세 발톱 경계와 양쪽 긴 궤적, 사이의 회피 통로")
	var cross := storm._make("cross", 1.0, 1.0)
	_check.call(cross.contains(Vector2(0, -9)) and cross.contains(Vector2(8, 0)) and not cross.contains(Vector2(2, 2)),
			"레이드 연격: 교차하는 두 축과 대각선 틈")
	var triple := storm._make("meteor", 1.0, 1.0)
	_check.call(triple.contains(Vector2(triple.spacing, 1)) and triple.contains(Vector2(-triple.spacing, -1))
			and not triple.contains(Vector2(triple.spacing * 0.5, 0)), "레이드 연격: 세 불덩이의 실제 낙점과 빈틈 구분")
	var nova := storm._make("nova", 1.0, 1.0)
	var ring := storm._make("ring", 1.0, 1.0)
	_check.call(nova.contains(Vector2.ZERO) and not nova.contains(Vector2(6,0))
			and not ring.contains(Vector2.ZERO) and ring.contains(Vector2(6,0)) and not ring.contains(Vector2(11,0)),
			"레이드 연격: 폭발은 멀리, 불고리는 안쪽 또는 최외곽에서 회피")
	var other := _clock(true)
	other.advance(4.4, other.pads[1])
	var hits := []
	other.impact.connect(func(_s: float, h: float) -> void: hits.append(h))
	other.advance(10.6, other.pads[1] + Vector2(0,3.301))
	_check.call(hits == [0.0], "레이드 연격: 커진 발판 폭발의 3.301칸은 안전")


func _interrupt() -> void:
	var clock := _clock()
	_reflect(clock)
	clock.advance(2.0, Vector2.ZERO)
	var casts := []
	clock.salvo.struck.connect(func(kind: String, _p: Vector2, _damage: float) -> void: casts.append(kind))
	var windup := clock.salvo.current.kind
	clock.hit(99999.0)
	_check.call(windup == "nova" and clock.salvo.current == null, "레이드 연격: 비늘 파괴로 준비 중 폭발 즉시 차단")
	clock.advance(13.0, Vector2.ZERO)
	_check.call(casts == ["cinder", "cinder"], "레이드 연격: 비늘 파괴 직후 쉬고 남은 두 번은 약한 낙진으로 대체")
	clock.next_round()
	_check.call(clock.salvo.current == null and clock.phase == 2, "레이드 연격: 다음 단계에 이전 표식이 남지 않음")
	_reflect(clock)
	clock.advance(9.35, Vector2.ZERO)
	casts.clear()
	clock.sweep.connect(func(_h: float) -> void: casts.append("sweep"))
	clock.hit(99999.0)
	clock.advance(5.65, Vector2.ZERO)
	_check.call(casts == ["cinder"], "레이드 연격: 불고리 타격 직후 파괴하면 28초에 쓸어내기 대신 낙진만 발동")
	clock.next_round()
	_reflect(clock)
	clock.advance(2.0, Vector2.ZERO)
	casts.clear()
	clock.hit(99999.0)
	clock.salvo.advance(30.0, Vector2.ZERO)
	_check.call(clock.hp == 0 and clock.salvo.current == null and casts.is_empty(), "레이드 연격: 마지막 비늘 파괴 즉시 예고와 남은 공격을 모두 취소")


func _last_chance() -> RaidTimeline:
	var clock := _clock()
	for i: int in roundi(_duration / 30.0) - 3:
		clock.advance(30.0, Vector2.ZERO)
		clock.next_round()
	return clock


func _fixed_steps() -> void:
	for hz: int in [30, 40, 60]:
		for speed: int in [1, 2]:
			var clock := _clock()
			_break_and_next(clock)
			_break_and_next(clock)
			var dt := float(speed) / float(hz)
			var missed := false
			for i: int in ceili(15.0 / dt):
				var t := i * dt
				var at := clock.pads[0] if t < 5.0 else (clock.pads[1] if t >= 11.6 - RaidTimeline.EPS else Vector2.ZERO)
				clock.advance(dt, at)
				if t + dt < 12.0 - RaidTimeline.EPS and clock.locked.size() > 1:
					missed = true
			_check.call(not missed and clock.open() and clock.rounds.back().pads_ms == [64400, 72000],
					"레이드: %dHz ×%d에서 종판 2개 확정 시각 일치" % [hz, speed])
	var idle := _clock()
	for i: int in roundi(_duration / 30.0):
		idle.advance(15.0, idle.pads[0])
		idle.hit(99999.0)
		idle.advance(15.0, idle.pads[0])
		if idle.verdict(1, 1) != "":
			break
		idle.next_round()
	_check.call(idle.hp == int(GameDB.bal("boss.shell_hp", [])[2]) and idle.elapsed == _duration - 15.0 and idle.verdict(1, 1) == "exhausted", "레이드: 한 판에서 움직이지 않으면 최대 피해로도 마지막 두 종을 통과할 수 없음")


func _deadline() -> void:
	var clock := _last_chance()
	clock.advance(15.01, Vector2.ZERO)
	_check.call(clock.verdict(1, 1) == "exhausted" and clock.elapsed == _duration - 75.0 and _valid(clock, "exhausted"), "레이드: 끝에서 세 번째 회차 실패 즉시 소진")
	clock = _last_chance()
	_reflect(clock)
	clock.advance(15.0, Vector2.ZERO)
	_check.call(clock.verdict(1, 1) == "exhausted" and _valid(clock, "exhausted"), "레이드: 반사 성공 후 두 회차 남을 때까지 미파괴 시 소진")
	for end_time: float in [_duration - 0.001, _duration]:
		clock = _last_chance()
		_reflect(clock)
		clock.advance(15.0, Vector2.ZERO)
		clock.hit(99999.0)
		_check.call(clock.verdict(1, 1) == "", "레이드: 두 회차 남은 순간에 껍질 파괴하면 다음 기회 유지")
		clock.next_round()
		_break_and_next(clock)
		_reflect(clock)
		_check.call(clock.verdict(1, 1) == "" and clock.elapsed == _duration - 15.0, "레이드: 마지막 반사 성공 후 잔여 15초 보장")
		clock.advance(end_time - clock.elapsed, Vector2.ZERO)
		clock.hit(99999.0)
		_check.call(clock.verdict(1, 1) == "victory" and _valid(clock, "victory"), "레이드: %.3f초 마지막 타격 승리와 정산 일치" % end_time)
		_check.call(clock.verdict(1, 0) == "hero" and clock.verdict(0, 0) == "stone", "레이드: 동시 소진 시 수호석 → 용사 → 격파 순서")
	clock = _last_chance()
	_break_and_next(clock)
	_break_and_next(clock)
	_reflect(clock)
	clock.advance(15.0, Vector2.ZERO)
	_check.call(clock.verdict(1, 1) == "timeout" and clock.hit(99999.0) == 0 and _valid(clock, "timeout"), "레이드: 제한 시간에 남은 체력은 시간 초과, 확정 후 타격 불가")


func _report(clock: RaidTimeline, outcome: String) -> Dictionary:
	return Rules.report(outcome == "victory", { "mode": "boss", "difficulty": "normal", "raid_id": _cfg.id, "raid_battle_id": "test",
			"survived_sec": clock.elapsed, "gold_earned": 0, "kills": 0, "boss_hp": clock.hp, "phase": clock.phase,
			"circle_ratio": 0.8, "hero_ratio": 1.0, "outcome": outcome, "echoes": clock.echoes,
			"rounds": clock.rounds, "attempts": clock.rounds.size() })


func _valid(clock: RaidTimeline, outcome: String) -> bool:
	return Rules.valid(_report(clock, outcome), _cfg)


func _rewards() -> void:
	var clock := _clock()
	_break_and_next(clock)
	_break_and_next(clock)
	_reflect(clock)
	clock.hit(99999.0)
	var body := _report(clock, "victory")
	_check.call(body.elapsed_ms == 75000 and Rules.valid(body, _cfg), "레이드: 첫 3회 연속 격파 75초 보고 유효")
	var invalid := body.duplicate(true)
	invalid.rounds[2].pads_ms[1] = int(invalid.rounds[2].pads_ms[0]) + 399
	_check.call(not Rules.valid(invalid, _cfg), "레이드: 두 종판 사이 399ms인 보고 거부")
	var book := {}
	var run_info := { "rules": _cfg, "start_day": "2026-12-17", "battle_id": "test" }
	var first := Rules.settle(book, run_info, body)
	run_info.battle_id = "second"
	var repeat := Rules.settle(book, run_info, body)
	_check.call(first.reward == 600 and first.new_record and repeat.reward == 0 and not repeat.new_record, "레이드: 첫 승리 500 + 일일 100, 같은 날 추가 지급 없음")
	run_info.battle_id = "third"
	run_info.start_day = "2026-12-18"
	body.circle_ratio = 0.9
	var later := Rules.settle(book, run_info, body)
	_check.call(later.reward == 100 and later.new_record and Rules.record(book).best_ratio == 0.9,
			"레이드: 다음 날 100, 동률 시 수호석 잔량으로 기록 갱신")
	var gift: Dictionary = _cfg["clear_reward"]
	var paid := func(receipt: Dictionary) -> bool:
		return gift.keys().all(func(key: String) -> bool: return int(receipt[key]) == int(gift[key]))
	_check.call(int(gift["claws"]) > 0 and paid.call(first) and paid.call(repeat) and paid.call(later), "레이드: 이길 때마다 발톱 · 비늘 · 보석 %s" % gift)
	var most := int(_cfg["clears_per_day"])
	run_info.start_day = "2026-12-19"
	var got := 0
	for i: int in most + 2:
		run_info.battle_id = "day%d" % i
		got += int(Rules.settle(book, run_info, body)["claws"])
	_check.call(got == most * int(gift["claws"]) and Rules.clears_left(book, "2026-12-19", _cfg) == 0 and Rules.clears_left(book, "2026-12-20", _cfg) == most,
			"레이드: 하루 %d번까지만, 다음 날 다시" % most)
	run_info.battle_id = "old"
	run_info.start_day = "2026-12-21"
	run_info.rules = _cfg.duplicate(true)
	run_info.rules.erase("clear_reward")
	run_info.rules.erase("clears_per_day")
	_check.call(int(Rules.settle(book, run_info, body)["claws"]) == 0, "레이드: 보상이 생기기 전에 시작한 판은 옛 규칙대로")
