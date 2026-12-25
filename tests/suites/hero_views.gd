## 다른 용사들의 여덟 방향과 초상
extends "res://tests/suite_rig.gd"


func test_other_hero_directions() -> void:
	var directions := [Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
			Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1)]
	for cls: String in ["knight", "berserker", "lancer", "paladin", "assassin", "priest", "warlock", "frost_witch", "druid", "pyromancer"]:
		var look := HeroLook.resolve(cls, "")
		var rig := HeroRig.create(cls, "", Player.height())
		var linked: bool = (GameDB.classes.has(cls) and str(look.get("body", "")) == "portrait_motion/" + cls and rig != null
				and rig.look.get("body") == look["body"] and rig._body.sprite_frames != null)
		check(linked, "겉모습: %s 전투에 직업별 동작 그림 연결" % cls)
		if not linked:
			if rig != null:
				rig.free()
			continue
		_check_portrait_pixels(cls, rig)
		var stances := {}
		for direction: Vector2 in directions:
			_check_hero_motion(cls, rig, direction)
			var facing: StringName = HeroRig.dir_anims(&"idle", direction)["anim"]
			var stance := rig._body.sprite_frames.get_frame_texture(facing, 0) as AtlasTexture
			if stance != null:
				stances[stance.region] = true
		check(stances.size() == 8, "대기: %s 전시 원화와 별개인 여덟 방향 전용 그림" % cls)
		var preview := HeroPreview.new()
		preview.size = Vector2(300, 320)
		add_child(preview)
		preview.show_hero(cls, "")
		var body := preview._body
		check(not preview._portrait.visible and body.sprite_frames == rig._body.sprite_frames
				and body.animation == &"idle" and body.is_playing(), "로비: %s 전투와 같은 동작 세트로 대기" % cls)
		preview.set_facing_left(true)
		preview.play_attack()
		check(not body.flip_h and body.animation == &"attack_down_left" and body.is_playing() and preview._once_t > 0.0,
				"로비: %s 좌향 공격을 한 번 재생" % cls)
		rig.face_dir(Vector2(-1, 1))
		rig.set_base_anim(&"idle")
		rig.attack(1.0, Vector2(-1, 1))
		var synced := true
		for i: int in body.sprite_frames.get_frame_count(&"attack_down_left"):
			body.frame = i
			rig._body.frame = i
			synced = (synced and is_equal_approx(body.rotation, -rig._body.rotation.z)
					and preview._pieces["whole"].flip_h and preview._glow.flip_h and preview._burst.flip_h
					and preview.pose() == rig.pose() and preview.head_pose() == rig.head_pose())
		check(synced, "로비: %s 프레임 전환 즉시 전투와 몸 기울기 · 머리 · 무기 일치" % cls)
		preview._process(preview._once_t + 0.01)
		check(body.animation == &"idle_down_left" and not body.flip_h and body.is_playing(), "로비: %s 공격 후 방향을 유지한 채 대기" % cls)
		rig._process(1.1)
		preview.travel(Vector2.ONE)
		body.set_frame_and_progress(5, 0.625)
		for direction: Vector2 in directions:
			preview.travel(direction)
			rig.face_dir(direction)
			rig.set_base_anim(&"run")
			rig._body.set_frame_and_progress(5, 0.625)
			rig._update_layers()
			check(body.animation == rig._body.animation and not body.flip_h and body.frame == 5
					and is_equal_approx(body.frame_progress, 0.625) and preview.pose() == rig.pose()
					and (body.scale * body.sprite_frames.get_frame_texture(body.animation, 5).get_size()).is_equal_approx(rig._frame_size),
					"지도: %s %s 전투와 걸음·손·크기 일치" % [cls, direction])
		preview.travel(Vector2.ZERO)
		check(body.animation == &"idle_up_right" and not body.flip_h, "지도: %s 멈추면 마지막 이동 방향으로 대기" % cls)
		preview.detail_view = true
		preview.show_hero(cls, "")
		preview.play_attack()
		preview._process(preview._once_t + 0.01)
		check(body.animation == &"pose" and preview._head.visible, "캐릭터 상세: %s 공격 후 전신 원화로 복귀" % cls)
		preview.free()
		rig.free()


## 이동과 반대 방향으로 공격한다. 이동 입력이 계속 들어와도 타격 전후로 공격 방향이 바뀌면 안 된다.
func _check_hero_motion(cls: String, rig: HeroRig, aim: Vector2) -> void:
	var body := rig._body
	var frames := body.sprite_frames
	var label := "%s %s" % [cls, aim]
	rig.face_dir(aim)
	rig.set_base_anim(&"idle")
	rig._t = rig._breath_sec * 0.5
	rig._update_breath(1.0)
	check(_matches_view(body, &"idle", aim) and frames.get_animation_loop(body.animation)
			and rig._top > 0.0 and rig.breath() > 1.0
			and is_equal_approx(body.scale.y, rig.breath()), "대기: %s 방향 그림과 발밑 기준 호흡" % label)
	_check_hero_track(label, rig, 1, aim)
	rig.set_base_anim(&"run")
	var running := (_matches_view(body, &"run", aim) and frames.get_animation_loop(body.animation)
			and frames.get_frame_count(body.animation) >= 4 and rig.anim_length(body.animation) > 0.0)
	check(running, "달리기: %s 방향 반복 재생" % label)
	if not running:
		return
	_check_hero_track(label, rig, 8, aim)
	rig.face_dir(-aim)
	rig.set_base_anim(&"run")
	body.set_frame_and_progress(2, 0.375)
	rig.attack(0.2, aim)
	var attack := body.animation
	var count := frames.get_frame_count(attack)
	var hit := int((rig._events.get(String(attack), {}) as Dictionary).get("hit", -1))
	check(_matches_view(body, &"attack", aim) and rig._attacking() and rig.has_hit_event()
			and not frames.get_animation_loop(attack) and hit > 0 and hit < count - 1,
			"공격: %s 준비와 마무리 사이에 타격" % label)
	_check_hero_track(label, rig, 3, aim)
	var hits: Array[int] = []
	var locked := true
	for i: int in count:
		body.frame = i
		rig.face_dir(-aim)
		rig.set_base_anim(&"run")
		locked = locked and _matches_view(body, &"attack", aim)
		for poll: int in 2:
			if rig.take_hit():
				hits.append(i)
	check(locked and hits == [hit], "공격: %s 반대 방향 이동 중에도 타격은 %d번 장에서 한 번만 (%s)" % [label, hit, str(hits)])
	rig._process(0.2)
	check(not rig._attacking() and _matches_view(body, &"run", -aim) and is_equal_approx(body.speed_scale, 1.0)
			and body.frame == 2 and is_equal_approx(body.frame_progress, 0.375), "공격 복귀: %s 반대 방향 달리기와 걸음 진행률 복원" % label)


func _check_hero_track(label: String, rig: HeroRig, min_poses: int, aim: Vector2) -> void:
	var body := rig._body
	var frames := body.sprite_frames
	var poses := {}
	var torsos := {}
	var angles := {}
	rig._t = rig._breath_sec * 0.5
	rig._update_breath(1.0)
	for i: int in frames.get_frame_count(body.animation):
		body.set_frame_and_progress(i, 0.375)
		rig._update_layers()
		var tex := frames.get_frame_texture(body.animation, i)
		var key := rig._frame_number()
		var frame := rig._current_frame if rig._attacking() else rig._rig_frame(key)
		var hand := JsonIO.vec2(frame.get("main"), Vector2(-1, -1))
		if tex == null or rig.pose().is_empty() or hand.x < 0.0:
			check(false, "%s %s %d번 장에 몸 또는 손 좌표 누락" % [label, body.animation, i])
			return
		var assembled := key == 0
		check((tex is AtlasTexture) != assembled and rig._head.visible == assembled
				and is_equal_approx(body.offset.y * 2.0, float(tex.get_height()))
				and (tex.get_size() * body.pixel_size).is_equal_approx(rig._frame_size * rig._ps)
				and body.position.is_zero_approx() and is_zero_approx(body.rotation.z) and not body.flip_h,
				"%s %s %d번 장의 원화 비율과 발밑 고정" % [label, body.animation, i])
		var held := rig._pieces["whole"] as Sprite3D
		var grip := JsonIO.vec2(rig.look["held"]["grip"], Vector2.ZERO)
		var actual := _held_point(held, grip)
		var expected := rig._local(hand, 0.0)
		var tip := _held_point(held, JsonIO.vec2(rig.look["held"]["tip"], Vector2.ZERO))
		var end := rig._weapon_local(rig.pose()["tip"], 0.0)
		# 회전 도중에는 실제로 표시한 방향의 원화를 기준으로 검사한다. 적중 때는 반드시 조준 방향이다.
		var view := String(body.animation)
		if rig._turn_body != null and rig._turn_body.visible:
			view = frame["turn_anim"]
			check(i != rig._hit_index and rig._turn_body.texture == frames.get_frame_texture(view, 0),
					"%s %s %d번 회전용 준비 그림과 타격 방향 분리" % [label, body.animation, i])
		var left := view.ends_with("_left") or view.ends_with("_up")
		if rig._attacking() and i == rig._hit_index:
			check(left == (aim.x < 0.0 or aim == Vector2.UP) and _matches_view(body, &"attack", aim),
					"%s 타격 장비와 몸의 좌우가 조준 방향에 일치" % label)
		check(held.flip_h == left and (rig.pose()["grip"] as Vector2).is_equal_approx(hand)
				and actual.distance_to(Vector2(expected.x, expected.y)) < rig._ps * 0.15
				and tip.distance_to(Vector2(end.x, end.y)) < rig._ps * 0.15,
				"%s %s %d번 실제 그림의 좌우, 손잡이와 끝점 일치" % [label, body.animation, i])
		if rig._pieces.has("tail"):
			var tail := rig._pieces["tail"] as Sprite3D
			var split := rig._attacking() and not view.contains("_up")
			check(tail.visible == split and held.region_enabled == split and (not split or (
					tail.render_priority < body.render_priority and held.render_priority > body.render_priority
					and _held_point(tail, grip).distance_to(actual) < rig._ps * 0.15)),
					"%s %s %d번 긴 자루 가림과 손 위치 일치" % [label, body.animation, i])
		torsos[tex] = true
		poses[[tex, hand]] = true
		angles[roundi(float(rig.pose()["deg"]) * 10.0)] = true
	var required_torsos := 2 if rig._attacking() else min_poses
	check(torsos.size() >= required_torsos and poses.size() >= min_poses and (min_poses == 1 or angles.size() >= 2),
			"%s %s 몸 그림 %d개, 손을 포함한 자세 %d개, 무기 각도 %d개" % [label, body.animation, torsos.size(), poses.size(), angles.size()])


## 그림의 원본 PNG 픽셀 (아틀라스 조각이면 그 영역만). 게임은 몸 시트를 VRAM 압축으로 쓰므로(docs/PERFORMANCE.md),
## 조립 검사는 압축 전 원본으로 한다 — 그림 제작물(rig_heroes.py 결과)이 원화와 픽셀까지 맞는지를 보는 검사라서
func _source_pixels(tex: Texture2D) -> Image:
	var atlas := tex as AtlasTexture
	var base := atlas.atlas if atlas != null else tex
	var image := Image.load_from_file(ProjectSettings.globalize_path(base.resource_path))
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image.get_region(Rect2i(atlas.region)) if atlas != null else image


## 상세 화면의 전시 자세에서 세 PNG를 다시 겹치면 전신 원화의 모든 불투명 픽셀과 윤곽이 남는다.
func _check_portrait_pixels(cls: String, rig: HeroRig) -> void:
	rig.set_base_anim(&"pose")
	rig._update_layers()
	var held := rig._pieces.get("whole") as Sprite3D
	var portrait := HeroLook.portrait(cls).get_image()
	if held == null or held.region_enabled or rig.pose()["pieces"].size() != 1 or rig._head == null or not rig._head.visible:
		check(false, "원화: %s 머리와 온전한 무기 한 장이 필요" % cls)
		return
	var body := _source_pixels(rig._body.sprite_frames.get_frame_texture(&"pose", 0))
	var head := _source_pixels(rig._head.texture)
	var weapon := _source_pixels(held.texture)
	var canvas := Image.create_empty(portrait.get_width(), portrait.get_height(), false, Image.FORMAT_RGBA8)
	var weapon_at := Vector2i(((rig.pose()["center"] as Vector2) - Vector2(weapon.get_size()) * 0.5).round())
	var head_at := Vector2i(((rig.head_pose()["center"] as Vector2) - Vector2(head.get_size()) * 0.5).round())
	if held.render_priority < rig._body.render_priority:
		canvas.blit_rect_mask(weapon, weapon, Rect2i(Vector2i.ZERO, weapon.get_size()), weapon_at)
	canvas.blit_rect_mask(body, body, Rect2i(Vector2i.ZERO, body.get_size()), Vector2i.ZERO)
	if held.render_priority > rig._body.render_priority:
		canvas.blit_rect_mask(weapon, weapon, Rect2i(Vector2i.ZERO, weapon.get_size()), weapon_at)
	canvas.blit_rect_mask(head, head, Rect2i(Vector2i.ZERO, head.get_size()), head_at)
	var differences := 0
	for y: int in portrait.get_height():
		for x: int in portrait.get_width():
			var src := portrait.get_pixel(x, y)
			var restored := canvas.get_pixel(x, y)
			if src.a8 != restored.a8 or (src.a8 == 255 and src != restored):
				differences += 1
	check(differences == 0, "원화: %s 세 겹 전시 자세와 전신 PNG 차이 %d픽셀" % [cls, differences])
