## 용사 움직임: 방향 · 달리기 · 공격 자세 · 팔 이음새 · 겹침 순서
extends "res://tests/suite_rig.gd"


## 방향 그림: 그 방향을 직접 그린 그림이 먼저, 없으면 반대쪽을 뒤집어 (뒤집으면 무기 든 손이 바뀐다). 대기 · 달리기 같은 규칙
func test_idle_directions() -> void:
	var cases := [[Vector2(1, 0), "right", "right", false], [Vector2(1, 1), "", "", false], [Vector2(0, 1), "down", "down", false],
			[Vector2(-1, 1), "down_left", "", true], [Vector2(-1, 0), "left", "right", true],
			[Vector2(-1, -1), "up_left", "up_right", true], [Vector2(0, -1), "up", "up", false],
			[Vector2(1, -1), "up_right", "up_right", false], [Vector2(0.95, 0.3), "right", "right", false]]
	for base: String in ["idle", "run", "attack"]:
		var ok := true
		for c: Array in cases:
			var d := HeroRig.dir_anims(StringName(base), c[0])
			var want := StringName(base if str(c[1]) == "" else "%s_%s" % [base, c[1]])
			var want_alt := StringName(base if str(c[2]) == "" else "%s_%s" % [base, c[2]])
			ok = ok and d["anim"] == want and not bool(d["flip"]) and d["alt"] == want_alt and bool(d["alt_flip"]) == bool(c[3])
		check(ok, "방향 그림(%s): 8방향 → 직접 그린 그림 먼저, 없으면 반대쪽 뒤집기 (아래 · 위는 안 뒤집음)" % base)
	check(HeroRig._same_motion(&"run", &"run_up_right") and HeroRig._same_motion(&"idle_left", &"idle")
			and not HeroRig._same_motion(&"run", &"idle_up"),
		"방향 그림: 같은 동작끼리 방향이 바뀌면 걸음 위치를 이어 간다 (처음부터 다시 틀면 같은 장면이 되풀이)")


## 모든 직업의 방향별 대기 · 달리기 · 공격과 타격 시점을 확인한다.
func test_hero_directions() -> void:
	var directions := [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
			Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]
	for cls: String in GameDB.classes:
		var rig := HeroRig.create(cls, "", Player.height())
		if rig == null:
			check(false, "방향 그림: %s 리그 없음" % cls)
			continue
		var body := rig._body
		var frames := body.sprite_frames
		var run_count := frames.get_frame_count(&"run")
		var run_sec := rig.anim_length(&"run")
		check(run_count == 8, "달리기: %s 한 주기에 8장" % cls)
		var run_slots := {}
		var drawn_holds := "res://art/sprites/raw/hero_motion/%s/grips.json" % cls
		var holds: Dictionary = (JsonIO.read(drawn_holds)["data"] as Dictionary)["holds"] if FileAccess.file_exists(drawn_holds) else {}
		for direction: Vector2 in directions:
			rig.face_dir(direction)
			for motion: StringName in [&"idle", &"run"]:
				var expected: StringName = HeroRig.dir_anims(motion, direction)["anim"]
				rig.set_base_anim(motion)
				check(body.animation == expected and not body.flip_h and frames.get_animation_loop(expected)
						and frames.get_frame_count(expected) >= (2 if motion == &"run" else 1),
						"방향 그림: %s %s 직접 재생 · 반복" % [cls, expected])
				var aligned := true
				for i: int in frames.get_frame_count(expected):
					body.frame = i
					var hand: Vector2 = rig.pose()["grip"]
					var tip: Vector2 = rig.pose()["tip"]
					if not holds.is_empty():
						var side := HeroRig.dir_anims(&"run", direction)["anim"].trim_prefix("run").trim_prefix("_") as String
						var hold: Dictionary = holds["down_right" if side.is_empty() else side][0 if motion == &"idle" else 1 + [0, 1, 1, 2, 2, 3, 3, 0][i]]
						var drawn := Vector2.UP.rotated(deg_to_rad(float(hold["blade"])))
						aligned = aligned and absf(rad_to_deg(drawn.angle_to(tip - hand))) < 1.0 and tip.y <= rig._frame_size.y
					elif direction.x != 0.0:
						aligned = aligned and (tip.x - hand.x) * direction.x > 0.0
						if motion == &"run" or absf(direction.y) > 0.0:
							aligned = aligned and (hand.x - rig._frame_size.x * 0.5) * direction.x > 0.0
					if cls == "swordsman" and motion == &"idle":
						aligned = aligned and tip.y <= rig._frame_size.y
				check(aligned, "무기 방향: %s %s 손과 끝점의 좌우 및 대기 높이 (grips.json 이 있으면 그어 둔 칼 방향 그대로)" % [cls, expected])
			for i: int in run_count:
				var texture := frames.get_frame_texture(body.animation, i) as AtlasTexture
				if texture != null and texture.atlas != null and texture.filter_clip:
					run_slots[texture.region] = true
			var half_sec := 0.0
			for i: int in range(run_count >> 1):
				half_sec += frames.get_frame_duration(body.animation, i) / frames.get_animation_speed(body.animation)
			check(frames.get_frame_count(body.animation) == run_count and is_equal_approx(rig.anim_length(body.animation), run_sec)
					and is_equal_approx(2.0 * half_sec, run_sec),
					"달리기: %s %s 방향에 관계없이 같은 주기로 양발을 번갈아 디딤" % [cls, body.animation])
			body.set_frame_and_progress(run_count - 1, 0.375)
			var attack: StringName = HeroRig.dir_anims(&"attack", direction)["anim"]
			rig.attack(0.2)
			var hit := int((rig._events.get(String(attack), {}) as Dictionary).get("hit", -1))
			var count := frames.get_frame_count(body.animation)
			check(body.animation == attack and not body.flip_h and not frames.get_animation_loop(attack)
					and rig._attacking() and rig.has_hit_event() and rig._hit_index == hit and hit > 0 and hit < count - 1,
					"방향 공격: %s %s 직접 재생 · 준비 → 타격 → 마무리" % [cls, attack])
			var shown := rig.anim_length(body.animation) / body.speed_scale
			var grip: Vector2 = rig.pose().get("grip", Vector2.ZERO)
			rig.face_dir(Vector2.LEFT)
			var locked := not body.flip_h
			rig.set_base_anim(&"run")
			rig._update_layers()
			check(locked and not body.flip_h and body.animation == attack and rig.pose().get("grip") == grip,
					"방향 공격: %s %s 이동 입력에도 공격 자세와 손 위치 유지" % [cls, attack])
			var hits: Array[int] = []
			var flash_pos := Vector3.ZERO
			var trail_ok := true
			for i: int in count:
				body.frame = i
				if i == hit and not (rig.look["rig"] as Dictionary).get("drawn_arms", false):
					var axis: Vector2 = rig.pose()["tip"] - rig.pose()["grip"]
					check(axis.normalized().dot(direction.normalized()) > cos(PI / 8.0),
							"무기 방향: %s %s 타격 때 끝점이 조준 방향 안에 있음" % [cls, attack])
				if cls == "mage" and attack == &"attack_down_left":
					check(rig.pose()["grip"].x < rig._frame_size.x * 0.5, "마법사 왼쪽 아래 시전 중 손이 바뀌지 않음")
				if rig._trail != null:
					var priority := rig._trail.material_override.render_priority
					trail_ok = trail_ok and (priority < rig._head.render_priority if rig._head.visible else priority < body.render_priority)
					if rig._fixed_art:
						var before := rig._trail_pts.size()
						rig._update_trail(0.01)
						if i == count - 1:
							check(before > 0 and rig._trail_pts.size() == before, "무기 궤적: %s %s 대기 복귀 시 역방향 잔상 없음" % [cls, attack])
						elif i == hit:
							var end := rig._weapon_local(rig.pose()["tip"], EquipPose.LAYER_TRAIL)
							check(not rig._trail_pts.is_empty() and end.distance_to(rig._trail_pts.back()["a"]) < rig._ps * 0.01,
									"무기 궤적: %s %s 타격 끝점 일치" % [cls, attack])
				for poll: int in 2:
					if rig.take_hit():
						hits.append(i)
						if rig.has_muzzle():
							flash_pos = rig._weapon_local(rig.pose()["tip"], HeroRig.Z_FLASH)
			if rig.has_muzzle():
				rig._update_flash(0.05)
				check(rig._flash.visible and rig._flash.position.is_equal_approx(flash_pos),
						"방향 공격: %s 발사광이 마무리 자세로 튀지 않음" % attack)
			if rig._trail != null:
				check(trail_ok, "방향 공격: %s 검 궤적을 얼굴 뒤에 표시" % attack)
			check(hits == [hit], "방향 공격: %s %s 타격은 %d번 장에서 한 번만 (%s)" % [cls, attack, hit, str(hits)])
			rig._process(0.2)
			check(shown <= 0.2 * HeroRig.ATTACK_FIT + 0.001 and not rig._attacking() and body.animation == &"run_left"
					and not body.flip_h and is_equal_approx(body.speed_scale, 1.0),
					"방향 공격: %s %s 공속에 맞춰 끝낸 뒤 최근 이동 방향으로 정상 속도 복귀" % [cls, attack])
			check(body.frame == run_count - 1 and is_equal_approx(body.frame_progress, 0.375),
					"달리기: %s %s 공격 도중 방향을 바꿔도 이전 발과 진행률 유지" % [cls, attack])
		check(run_slots.size() == 64, "달리기: %s 여덟 방향의 64칸이 서로 다름" % cls)
		var speed := float(GameDB.get_class_def(cls)["move_speed"])
		rig.set_base_anim(&"run", speed)
		check(rig._stride_speed > 0 and is_equal_approx(rig._stride_speed * body.speed_scale, speed),
				"달리기: %s 실제 이동 속도와 발 디딤 속도 일치" % cls)
		rig.attack(0.2)
		var attack_speed := body.speed_scale
		rig.set_base_anim(&"run", speed * 0.75)
		check(is_equal_approx(body.speed_scale, attack_speed), "달리기: %s 이동 속도가 공격 속도를 바꾸지 않음" % cls)
		rig._process(0.2)
		check(is_equal_approx(rig._stride_speed * body.speed_scale, speed * 0.75),
				"달리기: %s 공격 후 새 이동 속도 반영" % cls)
		for direction: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			rig.face_dir(direction)
			rig.set_base_anim(&"run")
			check(_matches_view(body, &"run", direction) and body.frame == 7 and is_equal_approx(body.frame_progress, 0.375),
					"달리기: %s 사선 전환 시 보폭과 진행률 유지" % cls)
		rig.face_dir(Vector2.UP)
		rig.set_base_anim(&"run")
		check(body.animation == &"run_up" and body.frame == run_count - 1 and is_equal_approx(body.frame_progress, 0.375),
				"달리기: %s 왼쪽에서 위로 꺾을 때 걸음 유지" % cls)
		rig.attack(0.2)
		rig.set_base_anim(&"idle")
		rig.set_base_anim(&"run")
		rig._process(0.2)
		check(body.animation == &"run_up" and body.frame == 0 and is_zero_approx(body.frame_progress),
				"달리기: %s 공격 중 한 번 멈췄다가 출발하면 새 걸음" % cls)
		rig._breath_amp = 0.0
		rig._update_breath(0.0)
		var drawn: bool = (rig.look["rig"] as Dictionary).get("drawn_arms", false)
		for direction: Vector2 in directions:
			if drawn:
				_check_drawn_attack(cls, rig, direction, false)
				_check_drawn_attack(cls, rig, direction, true)
				continue
			_check_attack_path(cls, rig, direction, false)
			_check_attack_path(cls, rig, direction, true)
			if cls == "pyromancer":
				_check_cast_tempo(rig, direction)
		_check_skipped_contact(cls, rig)
		if not drawn:
			_check_late_turn(cls, rig)
			_check_stride_turn(cls, rig)
		rig.face_dir(Vector2.LEFT)
		rig.set_base_anim(&"idle")
		rig.attack(1.0, Vector2.RIGHT)
		rig._process(1.0)
		check(body.animation == &"idle_right" and is_zero_approx(rig._stance.rotation.z),
				"정지 공격: %s 연속 공격 때 마지막 목표 방향으로 똑바로 복귀" % cls)
		rig.free()


## 타격점과 복귀 사이에 렌더 한 장이 통째로 지나도 발사점과 이벤트는 사라지지 않는다.
func _check_skipped_contact(cls: String, rig: HeroRig) -> void:
	var body := rig._body
	rig.face_dir(Vector2.LEFT)
	rig.set_base_anim(&"run")
	rig.attack(0.2, Vector2(1.0, -1.0))
	var hit := rig._hit_index
	body.set_frame_and_progress(hit, 0.0)
	rig._update_layers()
	var tip := rig._weapon_local(rig.pose()["tip"], 0.0)
	body.set_frame_and_progress(hit, 0.8)
	rig._update_layers()
	if rig._trail != null:
		rig._update_trail(0.01)
		var count := rig._trail_pts.size()
		var contact := tip + Vector3.BACK * EquipPose.LAYER_TRAIL * rig._gap
		var landed := count > 0 and (rig._trail_pts.back()["a"] as Vector3).distance_to(contact) < rig._ps * 0.01
		if cls in ["knight", "berserker"] or rig._fingers != null:
			for point: Dictionary in rig._trail_pts:
				landed = landed or (point["a"] as Vector3).distance_to(contact) < rig._ps * 0.01
			body.set_frame_and_progress(hit + 1, 0.0)
			rig._update_layers()
			rig._update_trail(0.01)
			var finish := rig._stance.basis * rig._weapon_local(rig.pose()["tip"], EquipPose.LAYER_TRAIL)
			check(rig._trail_pts.size() > count and (rig._trail_pts.back()["a"] as Vector3).distance_to(finish) < rig._ps * 0.01,
					"궤적: %s 위쪽 내려치기도 마무리 자세까지 이어짐" % cls)
			count = rig._trail_pts.size()
		body.set_frame_and_progress(hit + 1, 0.5)
		rig._update_layers()
		rig._update_trail(0.01)
		check(landed and rig._trail_pts.size() == count, "궤적: %s 위쪽 공격도 적중점을 포함하고 회수 중 늘지 않음" % cls)
	rig._process(0.3)
	check(body.animation == &"run_left" and rig.take_hit() and not rig.take_hit() and rig._hit_tip.distance_to(tip) < rig._ps * 0.01,
			"공격: %s 낮은 화면 갱신률에서도 적중 지점과 한 번의 발사 유지" % cls)


## 어느 발을 딛고 있든 같은 쪽으로 돌아선다. 중간 방향과 실제 손잡이·끝점도 같이 검사한다.
func _check_stride_turn(cls: String, rig: HeroRig) -> void:
	var body := rig._body
	var first := Vector2.ZERO
	var spread := 0.0
	var aligned := true
	for stride: int in 8:
		rig.face_dir(Vector2.LEFT)
		rig.set_base_anim(&"run")
		body.set_frame_and_progress(stride, 0.375)
		rig._update_layers()
		rig.attack(1.0, Vector2.RIGHT)
		var lead := 0.0
		for i: int in rig._hit_index:
			lead += body.sprite_frames.get_frame_duration(body.animation, i) / body.sprite_frames.get_animation_speed(body.animation)
		var axis := _slash_axis(rig, -0.58 * lead)
		if stride == 0:
			first = axis
		spread = maxf(spread, absf(rad_to_deg(first.angle_to(axis))))
		var points := _weapon_points(rig)
		var tip := rig._weapon_local(rig.pose()["tip"], 0.0)
		aligned = aligned and rig._turn_body.visible and rig._turn_body.texture == body.sprite_frames.get_frame_texture(&"attack_down", 0) \
				and _arm_joined(rig, points[0]) and points[1].distance_to(Vector2(tip.x, tip.y) / rig._ps) < 0.15
		rig._process(1.0)
	check(aligned and spread < 15.0, "방향 전환: %s 여덟 걸음에서 정면을 거쳐 같은 궤도 유지 (각도 차이 %.1f도)" % [cls, spread])


func _check_late_turn(cls: String, rig: HeroRig) -> void:
	rig.face_dir(Vector2.LEFT)
	rig.set_base_anim(&"run")
	rig.attack(1.0, Vector2.RIGHT)
	var body := rig._body
	body.set_frame_and_progress(body.sprite_frames.get_frame_count(body.animation) - 1, 0.93)
	rig._process(rig._once_t - 0.005)
	var before := _weapon_points(rig)
	var previous_body := rig._turn_body.texture
	var previous_angle := rig._arm[1].rotation.z
	rig.face_dir(Vector2.RIGHT)
	rig.set_base_anim(&"run")
	rig._update_layers()
	var now := _weapon_points(rig)
	check(rig._turn_body.visible and previous_body == rig._turn_body.texture
			and absf(angle_difference(previous_angle, rig._arm[1].rotation.z)) < 0.001,
			"방향 전환: %s 회수 중 새 입력 첫 순간에는 몸과 팔뚝의 자세 유지" % cls)
	rig._process(rig._once_t * 0.5)
	var middle := _weapon_points(rig)
	rig._process(rig._once_t + 0.001)
	var after := _weapon_points(rig)
	check(before[0].distance_to(now[0]) < 0.15 and before[1].distance_to(now[1]) < 0.15
			and middle[0].distance_to((before[0] + after[0]) * 0.5) < 0.15 and body.animation == &"run_right",
			"공격: %s 복귀 직전 입력 반전 시 보이는 손에서 출발해 새 걸음에 연결" % cls)


func _check_cast_tempo(rig: HeroRig, aim: Vector2) -> void:
	rig.face_dir(aim)
	rig.set_base_anim(&"idle")
	rig.attack(1.0, aim)
	var body := rig._body
	var frames := body.sprite_frames
	var previous := _weapon_points(rig)
	var max_turn := 0.0
	var max_move := 0.0
	var elapsed := 0.0
	var sample := 0.0
	for i: int in frames.get_frame_count(body.animation):
		var length := frames.get_frame_duration(body.animation, i) / frames.get_animation_speed(body.animation)
		while sample < elapsed + length:
			body.set_frame_and_progress(i, (sample - elapsed) / length)
			rig._update_layers()
			var points := _weapon_points(rig)
			max_move = maxf(max_move, previous[0].distance_to(points[0]))
			var turn := (previous[1] - previous[0]).angle_to(points[1] - points[0])
			max_turn = maxf(max_turn, absf(rad_to_deg(turn)))
			previous = points
			sample += 1.0 / 60.0
		elapsed += length
	check(max_turn < 26.0 and max_move < 25.0, "화염술사 %s 60fps 한 장당 최대 회전 %.2f도, 손 이동 %.2f픽셀" % [aim, max_turn, max_move])
	rig._process(1.0)


## 그림에 들어 있는 고유 기울기와 좌우 반전을 포함한 손→끝 방향을 실제 타격 시각 기준으로 읽는다.
func _slash_axis(rig: HeroRig, offset_sec: float) -> Vector2:
	var body := rig._body
	var frames := body.sprite_frames
	var remaining := offset_sec * frames.get_animation_speed(body.animation) * body.speed_scale
	var frame := rig._hit_index
	while remaining < 0.0 and frame > 0:
		frame -= 1
		remaining += frames.get_frame_duration(body.animation, frame)
	while frame >= 0 and frame < frames.get_frame_count(body.animation):
		var duration := frames.get_frame_duration(body.animation, frame)
		if remaining < duration:
			if remaining < 0.0:
				return Vector2.ZERO
			body.set_frame_and_progress(frame, remaining / duration)
			rig._update_layers()
			var points := _weapon_points(rig)
			return points[1] - points[0]
		remaining -= duration
		frame += 1
	return Vector2.ZERO


## 실제 표시된 그림의 좌표를 발 기준 픽셀로 환산한다. 기본 용사는 손잡이와 끝이 별도 영역에 있다.
func _weapon_points(rig: HeroRig) -> PackedVector2Array:
	var held: Dictionary = rig.look["held"]
	var grip := JsonIO.vec2(held["grip"], Vector2.ZERO)
	var whole := held.has("portrait_weapon")
	var handle: Sprite3D = rig._pieces["whole" if whole else "grip"]
	var blade: Sprite3D = rig._pieces["whole" if whole else "head"]
	var tip := JsonIO.vec2(held["tip"], grip) if whole else Vector2(grip.x, float(held["tip_y"]))
	return PackedVector2Array([_held_point(handle, grip) / rig._ps, _held_point(blade, tip) / rig._ps])


func _arm_joined(rig: HeroRig, grip: Vector2) -> bool:
	if rig._arm.size() != 2 or not rig._arm[0].visible or not rig._arm[1].visible:
		return false
	if rig._pieces.has("whole"):
		if not rig._pieces["whole"].visible:
			return false
	elif not rig._pieces["grip"].visible or not rig._pieces["head"].visible:
		return false
	var arm: Dictionary = rig.look["rig"]["arm"]
	var elbow := _held_point(rig._arm[0], JsonIO.vec2(arm["sleeve"]["end"], Vector2.ZERO))
	var joint := _held_point(rig._arm[1], JsonIO.vec2(arm["glove"]["start"], Vector2.ZERO))
	var fist := _held_point(rig._arm[1], JsonIO.vec2(arm["glove"]["end"], Vector2.ZERO))
	return elbow.distance_to(joint) < rig._ps * 0.15 and (fist / rig._ps).distance_to(grip) < 0.15


## 원화 키 사이도 60Hz로 확인한다. 팔 길이의 변화나 팔꿈치의 반전은 손잡이 오차만으로 잡히지 않는다.
func _check_arm_motion(rig: HeroRig, label: String) -> void:
	var body := rig._body
	var frames := body.sprite_frames
	var arm: Dictionary = rig.look["rig"]["arm"]
	var length := HeroArm.link_length(arm["sleeve"]) + HeroArm.link_length(arm["glove"])
	var previous := Vector2.ZERO
	var wrist := Vector2.ZERO
	var max_step := 0.0
	var max_turn := 0.0
	var stretch := 0.0
	var elapsed := 0.0
	var sample := 0.0
	for i: int in frames.get_frame_count(body.animation):
		var duration := frames.get_frame_duration(body.animation, i) / frames.get_animation_speed(body.animation)
		while sample < elapsed + duration:
			body.set_frame_and_progress(i, (sample - elapsed) / duration)
			rig._update_layers()
			for link: Sprite3D in rig._arm:
				stretch = maxf(stretch, absf(link.scale.x - 1.0))
			var forearm := Vector2.RIGHT.rotated(rig._stance.rotation.z + rig._arm[1].rotation.z)
			var hand := _weapon_points(rig)[0].rotated(rig._stance.rotation.z)
			if not previous.is_zero_approx():
				max_turn = maxf(max_turn, absf(rad_to_deg(previous.angle_to(forearm))))
				max_step = maxf(max_step, wrist.distance_to(hand) / length)
			wrist = hand
			previous = forearm
			sample += 1.0 / 60.0
		elapsed += duration
	check(stretch < 0.001 and max_turn < 60.0, "관절: %s 길이 변화 %.4f, 60Hz 최대 회전 %.1f도" % [label, stretch, max_turn])
	check(max_step < 0.70, "관절: %s 60Hz 한 장에 손이 이동한 최대 거리 / 팔 길이 %.3f" % [label, max_step])


## 공격 그림 원본 옆에 적어 둔 장별 무기 각도(위에서 시계 방향, 도). 없으면 빈 배열.
func _drawn_blades(cls: String, anim: StringName) -> Array:
	var path := "res://art/sprites/raw/hero_motion/%s/swings.json" % cls
	if not FileAccess.file_exists(path):
		return []
	var side := String(anim).trim_prefix("attack").trim_prefix("_")
	return ((JsonIO.read(path)["data"] as Dictionary)["blade"] as Dictionary)["down_right" if side.is_empty() else side]


## 팔을 자르지 않고 그린 그대로 쓰는 용사: 장마다 무기가 그려진 주먹에 붙고, 준비에서는 뒤로 · 타격에서는 겨눈 쪽으로 기울며, 한 번 때리고 제자리로 돌아온다.
func _check_drawn_attack(cls: String, rig: HeroRig, aim: Vector2, moving: bool) -> void:
	var body := rig._body
	var base := &"run" if moving else &"idle"
	rig.face_dir(-aim if moving else aim)
	rig.set_base_anim(base)
	rig.attack(1.0, aim)
	var label := "%s %s %s" % [cls, body.animation, aim]
	var side := -1.0 if aim.x < 0.0 or aim == Vector2.UP else 1.0
	var held := rig._pieces["whole" if rig._pieces.has("whole") else "head"] as Sprite3D
	var gripped := true
	var eased := true
	var layered := true
	var hits: Array[int] = []
	var tilt: Array[float] = []
	var reach: Array[float] = []
	var grasped := true
	var raised := true
	var followed := true
	var fist: Array[float] = []
	var drawn := _drawn_blades(cls, body.animation)
	var previous := {}
	for i: int in body.sprite_frames.get_frame_count(body.animation):
		for fraction: float in [0.0, 0.5, 0.99999]:
			body.set_frame_and_progress(i, fraction)
			rig._update_layers()
			var points := _weapon_points(rig)
			var hand := rig._local(JsonIO.vec2(rig._rig_frame(rig._frame_number())["main"], Vector2.ZERO), 0.0)
			gripped = gripped and points[0].distance_to(Vector2(hand.x, hand.y) / rig._ps) < 0.15
			layered = layered and (held.render_priority < body.render_priority) == (aim.y < 0.0)
			var axis := (points[1] - points[0]).normalized()
			if fraction == 0.0:
				if not previous.is_empty() and (previous["hand"] as Vector2).distance_to(points[0]) < 0.15:
					eased = eased and absf(rad_to_deg((previous["axis"] as Vector2).angle_to(axis))) < 1.0
				tilt.append(axis.x * side)
				reach.append(axis.dot(Vector2(aim.x, -aim.y).normalized()))
				fist.append(points[0].x * signf(aim.x))
				if i < drawn.size():
					followed = followed and absf(rad_to_deg(Vector2.DOWN.rotated(-deg_to_rad(drawn[i])).angle_to(axis))) < 1.0
			if rig._fingers != null:
				grasped = grasped and rig._fingers.visible == (aim.y >= 0.0) and (aim.y < 0.0 or rig._fingers.render_priority > held.render_priority)
				raised = raised and held.no_depth_test == (i >= rig._hit_index - 1) and rig._fingers.no_depth_test == held.no_depth_test
			previous = { "hand": points[0], "axis": axis }
			if rig.take_hit():
				hits.append(i)
	check(gripped and layered, "그린 팔 공격: %s 모든 장에서 무기가 그려진 주먹에 붙고 뒷모습에서만 몸 뒤로" % label)
	if rig._fingers == null:
		check(eased and tilt[1] < 0.0 and tilt[3] > 0.3, "그린 팔 공격: %s 뒤로 젖혔다가 겨눈 쪽으로 휘두름 (%.2f → %.2f)" % [label, tilt[1], tilt[3]])
	else:
		var hit := rig._hit_index
		check(not drawn.is_empty() and followed, "온몸 베기: %s 장마다 swings.json 에 그어 둔 무기 방향 그대로" % label)
		check(aim.x == 0.0 or fist[hit] > 40.0, "온몸 베기: %s 타격 때 주먹이 몸보다 겨눈 쪽에 나가 있음 (%.0f)" % [label, fist[hit]])
		if cls == "knight":
			check(reach[hit] > cos(PI / 8.0) and reach[1] < 0.35 and reach[1] < reach[hit - 1] and reach[hit - 1] < reach[hit],
					"온몸 베기: %s 칼을 젖혔다가 겨눈 쪽에서 맞음 (%.2f → %.2f → %.2f)" % [label, reach[1], reach[hit - 1], reach[hit]])
		check(grasped, "온몸 베기: %s 앞모습은 손가락이 손잡이를 덮고, 뒷모습은 몸이 가림" % label)
		check(raised, "온몸 베기: %s 휘두르는 순간부터 칼이 베는 적보다 앞에 보임" % label)
	check(hits == [rig._hit_index] and rig._arm.is_empty(), "그린 팔 공격: %s 타격 한 번, 잘라 낸 팔 없음" % label)
	rig._process(1.0)
	check(_matches_view(body, base, -aim if moving else aim) and is_zero_approx(rig._stance.rotation.z), "그린 팔 공격: %s 끝나면 원래 동작으로" % label)
	check(not held.no_depth_test, "그린 팔 공격: %s 끝나면 칼도 앞뒤 가림을 지킴" % label)


## 키 경계 양쪽에서 그려진 손과 끝을 비교한다. 보간 중에도 팔꿈치와 주먹이 이어지고 타격 장의 원래 좌표에 도달해야 한다.
func _check_attack_path(cls: String, rig: HeroRig, aim: Vector2, moving: bool) -> void:
	var body := rig._body
	var base := &"run" if moving else &"idle"
	rig.face_dir(-aim if moving else aim)
	rig.set_base_anim(base)
	body.set_frame_and_progress(2 if moving else 0, 0.375)
	rig._update_layers()
	var label := "%s %s %s" % [cls, body.animation, aim]
	var previous := _weapon_points(rig)
	rig.attack(1.0, aim)
	_check_arm_motion(rig, label)
	var worst := 0.0
	var joined := true
	var landed := false
	var hits: Array[int] = []
	for i: int in body.sprite_frames.get_frame_count(body.animation):
		for fraction: float in [0.0, 0.25, 0.5, 0.75, 0.99999]:
			body.set_frame_and_progress(i, fraction)
			rig._update_layers()
			var points := _weapon_points(rig)
			if fraction == 0.0:
				for j: int in points.size():
					worst = maxf(worst, previous[j].distance_to(points[j]))
				if i == rig._hit_index:
					var key := rig._rig_frame(rig._frame_number())
					var hand := rig._local(JsonIO.vec2(key["main"], Vector2.ZERO), 0.0)
					landed = points[0].distance_to(Vector2(hand.x, hand.y) / rig._ps) < 0.15 and is_zero_approx(rig._stance.rotation.z) and body.visible
			if rig.take_hit():
				hits.append(i)
			joined = joined and _arm_joined(rig, points[0])
			previous = points
	check(landed and hits == [rig._hit_index], "공격: %s 지정된 손 위치에서 타격 한 번" % label)
	rig._process(1.0)
	var resumed := _weapon_points(rig)
	for j: int in resumed.size():
		worst = maxf(worst, previous[j].distance_to(resumed[j]))
	check(joined and rig._arm.size() == 2 and not rig._arm[0].visible and not rig._arm[1].visible, "공격: %s 소매·장갑·손잡이 연결과 복귀" % label)
	check(worst < 0.15 and _matches_view(body, base, -aim if moving else aim),
			"공격: %s 진입·키 경계·복귀의 손과 끝 최대 오차 %.4f픽셀" % [label, worst])


func test_hero_rig_in_battle() -> void:
	for cls: String in ["swordsman", "mage"]:
		for wid: String in GameDB.weapons:
			if str(GameDB.weapons[wid]["class"]) != cls:
				continue
			Profile.equip_weapon(cls, wid)
			var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
			battle.enter({ "class_id": cls })
			add_child(battle)
			await get_tree().process_frame
			await get_tree().process_frame
			var hero: Player = battle._players[0]
			var rig := hero._sprite
			check(rig != null, "전투 용사 그림: %s · %s → HeroRig" % [cls, wid])
			if rig != null:
				check(rig.has_head() and not rig.head_pose().is_empty(), "전투 용사 그림: %s 얼굴 겹이 목 자리에" % cls)
			if rig != null and rig.has_weapon():
				check(str(rig.look["weapon_id"]) == wid and not rig.pose().is_empty(), "전투 용사 그림: %s 손에 '%s'" % [cls, wid])
				var staff := str(GameDB.weapons[wid]["type"]) == "staff"
				check(rig.has_muzzle() == staff, "전투 용사 그림: 지팡이만 끝에서 쏨 (%s)" % wid)
				if staff:
					var tip := rig.muzzle_global()
					check(tip.y > hero.global_position.y + 0.5, "전투 용사 그림: 지팡이 끝이 발보다 위 (%.2f)" % (tip.y - hero.global_position.y))
				rig._body.play(&"idle")
				rig._t = rig._breath_sec * 0.5
				rig._update_breath(1.0)
				rig._update_layers()
				var lifted := rig._head.position.y
				check(rig.breath() > 1.0 and is_equal_approx(rig._body.scale.y, rig.breath()), "대기 숨쉬기: 대기 한 장의 몸이 발밑 기준으로 늘어남 (%s, ×%.3f)" % [cls, rig.breath()])
				rig._t = 0.0
				rig._update_breath(1.0)
				rig._update_layers()
				check(is_equal_approx(rig.breath(), 1.0) and rig._head.position.y < lifted, "대기 숨쉬기: 내쉬면 머리도 같이 내려옴 (%s)" % cls)
				rig.play_once(&"attack", 0.25)
				rig._process(0.05)
				check(not rig.pose().is_empty(), "전투 용사 그림: 휘두르는 중에도 무기가 손에 (%s)" % wid)
				rig._t = rig._breath_sec * 0.5
				rig._update_breath(1.0)
				check(is_equal_approx(rig.breath(), 1.0), "대기 숨쉬기: 공격 중에는 숨쉬기 멈춤 (%s)" % cls)
				var nums: Array = rig._indices.get("attack", [])
				if nums.size() > 1:
					rig._body.frame = 1
					var want := JsonIO.vec2(rig._rig_frame(int(nums[1])).get("main"), Vector2.ZERO)
					check((rig.pose()["grip"] as Vector2).is_equal_approx(want), "전투 용사 그림: 몸 프레임이 넘어가는 그 순간 무기도 그 프레임 손 자리로 (%s, 한 화면 늦으면 칼이 손에서 떨어져 보임)" % wid)
				battle._cam.position += Vector3(6.0, 0.0, 0.0)
				rig._process(0.0)
				check(not rig._head.no_depth_test and not rig._body.no_depth_test and rig._body.render_priority > 0
						and rig._head.render_priority > rig._body.render_priority
						and rig._over.render_priority > rig._head.render_priority,
						"전투 용사 그림: 화면 가장자리에서도 몸 · 얼굴 · 덮개 순서, 깊이 검사로 앞의 나무 · 타워 · 몬스터에 가려짐 (%s)" % wid)
			get_tree().paused = false
			battle.queue_free()
			await get_tree().process_frame
	Profile.equip_weapon("swordsman", "")
	Profile.equip_weapon("mage", "")


## 전투: 용사 그림이 HeroRig, 무기를 바꾸면 손에 든 그림이 바뀌고 지팡이는 끝에서 쏜다
## 앞뒤 가림 한 가지 규칙: 나무 · 바위 · 풀도 용사 · 몬스터 · 타워와 같은 billboard_pull 만큼 카메라 쪽으로 당겨져 밑동 자리대로 가려지고,
## 숲 소품(나무 · 바위 · 덤불)만 용사 투시(hero_reveal.gdshaderinc)를 한다. 증거 도구: tools/verify/depth_shots
func test_depth_rule() -> void:
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman" })
	add_child(battle)
	await get_tree().process_frame
	var pull := float(GameDB.bal("visual.billboard_pull", 0.0))
	var props := 0
	var same_pull := 0
	var reveal := 0
	for node: Node in battle._world.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (node as MultiMeshInstance3D).multimesh.mesh
		var mat := mesh.surface_get_material(0) as ShaderMaterial if mesh != null else null
		if mat == null or mat.shader == null or mat.shader.resource_path != MapView.BATCHES.SHADER:
			continue
		props += 1
		if is_equal_approx(float(mat.get_shader_parameter("pull")), pull):
			same_pull += 1
		if bool(mat.get_shader_parameter("can_reveal")):
			var under := mat.next_pass as ShaderMaterial
			var veil := under.next_pass as ShaderMaterial if under != null else null
			if (under != null and under.shader.resource_path == MapView.BATCHES.UNDER and under.render_priority == Visuals.HERO_UNDER_PRIORITY
					and veil != null and veil.shader.resource_path == MapView.BATCHES.VEIL and veil.render_priority == Visuals.HERO_VEIL_PRIORITY):
				reveal += 1
	check(pull > 0.0 and props > 0 and same_pull == props, "앞뒤 가림: 소품 %d 종류 모두 용사 · 몬스터 · 타워와 같은 만큼 당김 (%.2f)" % [props, pull])
	check(reveal > 0 and reveal < props,
			"앞뒤 가림: 숲 소품만 용사 투시 — 아래 그리기(용사 겹보다 먼저) → 덮개(용사 겹 다음) 사슬 (%d / %d)" % [reveal, props])
	check(battle._reveal_radius > 0.0 and battle._reveal_lift > 0.0, "앞뒤 가림: 용사 투시 반지름 · 몸 가운데 높이를 balance 에서 읽음")
	var foot := battle._circle.global_position
	foot.y = battle._layout.ground_height_at(Vector2.ZERO)
	var rear := battle._circle.canopy_in_front(foot + Vector3.FORWARD * 5.0, battle._cam)
	check(rear.w > 0.0 and Visuals.REAR_TOWER_PRIORITY < Visuals.GROVE_BACK_PRIORITY,
			"수호나무: 뒤쪽 탑은 가장 먼 잎보다 먼저 그림")
	check(battle._circle.canopy_in_front(foot + Vector3.BACK * 5.0, battle._cam) == Vector4.ZERO
			and battle._circle.canopy_in_front(foot + Vector3.FORWARD * 15.0, battle._cam) == Vector4.ZERO,
			"수호나무: 앞쪽과 수관 밖의 탑은 원래 그리기 순서를 유지")
	battle.queue_free()
	await get_tree().process_frame
