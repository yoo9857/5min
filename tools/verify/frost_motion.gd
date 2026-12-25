## 같은 목표를 네 방향에서 공격하는 실제 Monster를 고정 시간 간격으로 검사한다.
## 일반 실행은 30fps의 검토 영상 프레임, --headless 실행은 위치·타격·방향만 기록한다.
extends Node

const HEADINGS := [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]
const ORIENT := ["side","up","side","down"]
const CAPTIONS := ["오른쪽","위쪽","왼쪽","아래쪽"]
const SIZE := Vector2i(1600,900)
const STEP := 1.0/60.0
const INK := Color("f5f5e8")
const TEAL := Color("8de7d9")
const GOLD := Color("ffcc7d")
const FOREST := ["slime","goblin","bat","orc_elite","golem_boss","thorn_snail","axe_mantis","lantern_jelly","iron_pangolin","rose_hydra"]
const RETREAT := 42
var _forest := false
var _dir := "res://evidence/chapter2/foes/"
var _screen: SubViewport
var _board: Node2D
var _font: Font
var _entries: Array[Dictionary] = []
var _issues: Array[String] = []
var _walk := 96
var _ticks := 138
var _heading := 0
var _tick := 0
var _hits := 0
var _cells := {}
var _slots := {}
var _rows: Array = []


class Receiver extends Node3D:
	var hit_radius := 0.32
	var damage := 0.0

	func take_damage(amount: float,_attacker: Node) -> void:
		damage += amount


func _ready() -> void:
	_forest = "forest" in OS.get_cmdline_user_args()
	if _forest:
		_dir = "res://evidence/chapter1/motion/"
		_walk = 180
		_ticks = _walk+RETREAT+30
	elif "regression" in OS.get_cmdline_user_args():
		_dir = "res://evidence/chapter1/motion/winter/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir+"frames"))
	var render := DisplayServer.get_name() != "headless"
	Profile.unlock_all = true
	Profile.open("user://frost_animation.json")
	Profile.set_setting("language","ko")
	var before := GameLog.error_count
	if render:
		_screen = SubViewport.new()
		if "--field-only" in OS.get_cmdline_user_args():
			add_child(_screen)
			await _field()
			get_tree().quit()
			return
		_board = Node2D.new()
		_font = UiTheme.font_for("ko")
		_screen.size = SIZE
		_screen.disable_3d = true
		_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_screen)
		_screen.add_child(_board)
		_board.draw.connect(_draw_board)
	var count := 5 if _forest and "base" in OS.get_cmdline_user_args() else 10
	for i: int in count:
		var stage := "pass_%d" % (i+1)
		if _forest:
			stage = "forest_%d" % [1,3,7,5,10,2,4,5,6,8][i]
		var id: String = FOREST[i] if _forest else GameDB.FROST.featured_role(stage,"")
		var key := id if _forest else GameDB.FROST.species(stage,id)
		var target := Receiver.new()
		var mob := Monster.new()
		add_child(target)
		add_child(mob)
		mob.process_mode = Node.PROCESS_MODE_DISABLED
		var map := GameDB.layout_for_stage(stage)
		var spec := GameDB.get_monster(id)
		mob.spawn(id,spec,Vector3.ZERO,1.0,PackedVector2Array(),0.0,map)
		var valid: bool = mob._motion is Monster.FOREST_MOTION if _forest else (mob._motion is Monster.WINTER_MOTION and key == GameDB.FROST.FEATURED[i])
		if not valid or mob._sprite == null:
			_issues.append(stage+" artwork")
			continue
		mob._motion._gait = fposmod(0.07+0.139*i,1.0)
		var label := T.foe(stage,id)
		_entries.append({"target":target,"mob":mob,"id":id,"stage":stage,"key":key,"name":label,"limit":mob.hit_radius+target.hit_radius+float(spec.attack_range)})
	var data: Array = []
	for h: int in 4:
		_heading = h
		for tick: int in _ticks:
			_tick = tick
			var sample: Array = []
			for unit: Dictionary in _entries:
				_drive(unit)
				sample.append(_snapshot(unit.mob))
			data.append(sample)
			if render and tick%2==0:
				_board.queue_redraw()
				await RenderingServer.frame_post_draw
				var img := _screen.get_texture().get_image()
				if img.save_jpg(_dir+"frames/%04d.jpg" % ((h*_ticks+tick)/2),0.955) != OK:
					_issues.append("frame")
				if tick in [54,_walk+4]:
					img.save_png(_dir+"%s_%s.png" % [ORIENT[h] if h!=2 else "left","walk" if tick<_walk else "hit"])
	if _hits != count*4:
		_issues.append("hits %d / %d" % [_hits,count*4])
	for unit: Dictionary in _entries:
		var mob: Monster = unit.mob
		_rows.append({"stage":unit.stage,"name":unit.name,"key":unit.key,"role":unit.id})
		if _forest and not render:
			_check_pursuit(mob,unit.key)
			_rows.back()["plants"] = _check_plants(mob,unit.key)
			if unit.key in ["orc_elite","golem_boss"]:
				_rows.back()["restarts"] = _check_restarts(mob,unit.key)
		mob.on_despawn()
		mob.spawn(unit.id,GameDB.get_monster(unit.id),Vector3.ZERO,1.0)
		if not mob._motion is Monster.FOREST_MOTION or mob._sprite.material_override != null or mob._visual_id != unit.id:
			_issues.append(unit.key+" reset")
		mob.on_despawn()
		mob.visible = false
	var waves := _march_check() if _forest and not render else 0
	var report := {"issues":_issues,"errors":GameLog.error_count-before,"hits":_hits,"poses":_cells.size(),"waves":waves,
			"actors":_rows,"duration":_ticks,"fps":60,"contact":_walk}
	if _forest:
		report["restart"] = _walk+RETREAT
	if render or not _forest:
		report.erase("waves")
	var report_name := "motion" if render else "checks"
	JsonIO.write(_dir+report_name+".json",report,false)
	if not render:
		JsonIO.write(_dir+"poses.json",data,false)
	print("FOREST " if _forest else "FROST ",_hits," hits, ",_cells.size()," poses ",_issues," errors=",report.errors)
	if render:
		await _field()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if _issues.is_empty() and report.errors == 0 else 1)


## 왼쪽을 보는 그림이 따로 있는 마물(골렘)은 그 이름으로, 나머지는 옆 그림을 뒤집어 확인한다.
func _dir_of(sprite: SpriteVisual,h: int) -> String:
	return "left" if h==2 and sprite.sprite_frames.has_animation(&"stride_left") else ORIENT[h]


func _mirrored(sprite: SpriteVisual,h: int) -> bool:
	return h==2 and not sprite.sprite_frames.has_animation(&"stride_left")


## 공격 직후 목표가 뒤로 빠진 상황. 타격 방향을 지킨 뒤 지체 없이 보행으로 돌아가야 한다.
func _check_plants(mob: Monster,key: String) -> Array:
	var samples := []
	var motion := mob._motion as Monster.FOREST_MOTION
	var sprite := mob._sprite
	for h: int in 4:
		for k: int in 4:
			motion._gait = 0.25*k
			motion.face(HEADINGS[h],true,motion._lead*0.78)
			motion.advance(sprite,0.,1.,1.)
			var index := (k+2)%4 if h==2 and motion._footed else k
			if sprite.animation!=StringName("plant_"+_dir_of(sprite,h)) or sprite.frame!=index or sprite.flip_h!=_mirrored(sprite,h):
				_issues.append("%s plant %d %d" % [key,h,k])
				continue
			var tex := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) as AtlasTexture
			_cells[_mark(tex)] = true
			samples.append(_snapshot(mob)[0])
	return samples


## 즉시 추격·회수 중 추격·제자리 대기 후 출발. 양발과 반전 방향을 따로 검증한다.
func _check_restarts(mob: Monster,key: String) -> Array:
	var samples := {}
	var sprite := mob._sprite
	for h: int in 4:
		var facing: Vector2 = HEADINGS[h]
		var vec := Vector3(facing.x,0,facing.y)
		for foot: int in 2:
			for escape: int in [3,10,48]:
				mob._motion._gait = 0.5*foot
				var seen := []
				var start := 3*((1-foot) if h==2 else foot)
				for tick: int in range(escape+40):
					mob._swing_age = tick*STEP
					mob._swing(vec,1.,STEP,tick>=escape)
					if sprite.animation==StringName("stride_"+_dir_of(sprite,h)):
						break
					if sprite.animation==StringName("resume_"+_dir_of(sprite,h)):
						if tick<escape or sprite.flip_h!=_mirrored(sprite,h):
							_issues.append(key+" early step")
						if seen.is_empty() or seen.back()!=sprite.frame:
							seen.append(sprite.frame)
						var tex := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) as AtlasTexture
						_cells[_mark(tex)] = true
						samples[_snapshot(mob)[0]] = true
				if seen!=[start,start+1,start+2] or sprite.animation!=StringName("stride_"+_dir_of(sprite,h)):
					_issues.append("%s restart %d %d %d %s" % [key,h,foot,escape,seen])
	return samples.keys()


func _check_pursuit(mob: Monster,key: String) -> void:
	var pos := mob.global_position
	mob._swing_age = 0.
	mob._swing(Vector3.RIGHT,1.,STEP)
	mob._swing_age = 0.05
	mob._swing(Vector3.LEFT,1.,STEP,true)
	var sprite := mob._sprite
	if sprite.flip_h or sprite.animation!=&"attack_side":
		_issues.append(key+" early turn")
	mob._swing_age = 0.21
	mob._swing(Vector3.LEFT,1.,STEP,true)
	if sprite.flip_h!=_mirrored(sprite,2) or sprite.animation not in [&"walk_side",&"stride_side",&"resume_side",&"stride_left",&"resume_left"]:
		_issues.append(key+" late pursuit")
	if sprite.offset.x<0. or mob.global_position!=pos:
		_issues.append(key+" reversed impact")
	_check_release(mob,key,3)
	_check_release(mob,key,10)


## 접촉 직후나 회수 도중 도주해도 낫·갑옷·꽃을 거두고 방향을 돌리는지 확인한다.
func _check_release(mob: Monster,key: String,escape: int) -> void:
	var sprite := mob._sprite
	mob._swing_age = 0.
	mob._swing(Vector3.RIGHT,1.,STEP)
	var last := 0
	var returns := {}
	for tick: int in range(1,escape+12):
		mob._swing_age = tick*STEP
		mob._swing(Vector3.LEFT if tick>=escape else Vector3.RIGHT,1.,STEP,tick>=escape)
		if sprite.animation in [&"stride_side",&"resume_side",&"stride_left",&"resume_left"]:
			var near_idle := sprite.sprite_frames.get_frame_count(&"attack_side")-2
			if sprite.flip_h!=_mirrored(sprite,2) or last<near_idle or returns.size()<3:
				_issues.append("%s skipped return %d %s" % [key,escape,returns.keys()])
			return
		if sprite.animation!=&"attack_side" or sprite.frame<last or sprite.flip_h:
			_issues.append(key+" broken release")
			return
		if tick>=escape:
			returns[sprite.frame] = true
		last = sprite.frame
	_issues.append(key+" stalled after attack")


## 모든 관문에서 시간표의 첫 무리를 실제 풀로 소환하고, 동시 상한의 마지막 자리는 보스가 쓰는지 본다.
func _march_check() -> int:
	var tested := 0
	for stage: String in GameDB.stage_ids("forest"):
		var map := GameDB.layout_for_stage(stage)
		var pools := {}
		for id: String in GameDB.wave_ids(stage):
			var pool := ObjectPool.new()
			add_child(pool)
			pool.setup(id,func() -> Node: return Monster.new(),8)
			pools[id] = pool
		var boss_entry := {}
		var march := GameDB.stage_waves(stage)
		for entry: Dictionary in march:
			var spawner := WaveSpawner.new()
			add_child(spawner)
			spawner.setup([entry],pools,map,8,0.,300.,GameDB.bal("march",{}))
			spawner.update(float(entry.start))
			var pool: ObjectPool = pools[entry.monster]
			if pool.active_count()!=int(entry.count):
				_issues.append(stage+" missing "+str(entry.monster))
			for actor: Monster in pool._active.values():
				if actor._visual_id!=entry.monster or not actor.is_marching() or actor._motion==null:
					_issues.append(stage+" invalid "+str(entry.monster))
			if GameDB.monsters[entry.monster].get("is_boss",false):
				boss_entry = entry
			pool.release_all()
			spawner.queue_free()
			tested += 1
		var cap := WaveSpawner.new()
		add_child(cap)
		cap.setup(march,pools,map,2,0.,300.,{})
		cap.call_one({ "monster": march[0].monster }, 0., march[0].gate)
		cap.call_one({ "monster": boss_entry.monster }, boss_entry.start, boss_entry.gate)
		if cap.alive_count()!=2 or pools[boss_entry.monster].active_count()!=1:
			_issues.append(stage+" missing boss")
		for pool: ObjectPool in pools.values():
			pool.release_all()
			pool.queue_free()
		cap.queue_free()
	print("GATES ",tested," | BOSSES ",GameDB.stage_ids("forest").size())
	return tested


## 촬영용 대형만 지정한다. 일반 전투와 같은 전장, 마물, 그림자와 카메라를 사용한다.
func _field() -> void:
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for num: int in ([1,8] if _forest else [1,6,8,10]):
		var stage_id := ("forest_%d" if _forest else "pass_%d") % num
		var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
		battle.enter({"class_id":"swordsman","stage_id":stage_id})
		add_child(battle)
		await get_tree().create_timer(0.52).timeout
		battle.set_process(false)
		battle._hud.visible = false
		battle._cam.position = battle._cam_offset+Vector3(0,0,4.4)
		for player: Player in battle._players:
			player.process_mode = Node.PROCESS_MODE_DISABLED
		var formation := [Vector2(-2.65,9.6),Vector2(0,9.8),Vector2(2.65,9.6),Vector2(-3.65,6.65),Vector2(3.65,6.65)]
		for i: int in 5:
			var at: Vector2 = formation[i]
			var unit := Monster.new()
			var role: String = FOREST[i+5] if _forest and num==8 and not "base" in OS.get_cmdline_user_args() else GameDB.FROST.ROLES[i]
			battle._world.add_child(unit)
			unit.spawn(role,GameDB.get_monster(role),Vector3(at.x,battle._layout.height_at(at),at.y),1.0,
					PackedVector2Array([at,Vector2(0,10.3)]),0.0,battle._layout)
			unit._arrival = 0.0
			unit._show_arrival()
			unit._motion._gait = float(i)*0.19
			unit._physics_process(STEP)
			unit.set_physics_process(false)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_dir+"field_%d.png" % num)
		battle.queue_free()
		await get_tree().process_frame


func _drive(unit: Dictionary) -> void:
	var mob: Monster = unit.mob
	var target: Receiver = unit.target
	var heading: Vector2 = HEADINGS[_heading]
	var vec := Vector3(heading.x,0,heading.y)
	if _tick == 0:
		mob.global_position = Vector3.ZERO
		target.damage = 0.0
		target.position = vec*(float(unit.limit)+(_walk-0.5)*STEP*mob.current_speed())
		mob._target = target
		mob._retarget_cd = 5.0
		mob._attack_cd = 0.0
		mob._swing_age = 1.0
	if _forest and _tick == _walk+RETREAT:
		target.position += vec*4.
	var old := mob.global_position
	var previous := target.damage
	mob._physics_process(STEP)
	var sprite := mob._sprite
	var expected := _dir_of(sprite,_heading)
	var same := str(sprite.animation).ends_with("_"+expected) and sprite.flip_h==_mirrored(sprite,_heading)
	if not same and _issues.size()<8:
		_issues.append("%s %d %s" % [unit.key,_tick,sprite.animation])
	var impact := target.damage>previous
	if impact:
		_hits += 1
	if impact != (_tick==_walk) or (impact and (sprite.animation != StringName("attack_"+expected) or sprite.frame!=0)):
		if _issues.size()<8:
			_issues.append("%s %s hit at %d" % [unit.key,expected,_tick])
	if _tick<_walk and (mob.global_position-old).dot(vec)<0.00001 and _issues.size()<8:
		_issues.append(unit.key+" stalled")
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) as AtlasTexture
	if tex != null:
		_cells[_mark(tex)] = true
	elif _issues.size()<8:
		_issues.append(unit.key+" missing cell")


func _mark(tex: AtlasTexture) -> String:
	return tex.atlas.resource_path+str(tex.region.position)


## 기본 시트에서 몇 번 칸인가. PC 에서 두 배 시트를 읽는 마물도 컷 번호는 같다
func _slot(mob: Monster) -> int:
	var id := mob._visual_id
	if not _slots.has(id):
		_slots[id] = JSON.parse_string(FileAccess.get_file_as_string("res://art/sprites/"+id+"/"+id.get_file()+".json")).atlas.cells
	var cut: int = SpriteVisual.frames_of(id).indices[String(mob._sprite.animation)][mob._sprite.frame]
	return int(_slots[id][str(cut)])


func _snapshot(mob: Monster) -> Array:
	var s := mob._sprite
	var tex := s.sprite_frames.get_frame_texture(s.animation,s.frame) as AtlasTexture
	var tall := float(tex.get_height())
	var f := tall*s.pixel_size/mob.visual_height
	var anchor := Vector2(s.offset.x,s.offset.y-tall*0.5)/tall
	return [_slot(mob),int(s.flip_h),snappedf(f*s.scale.x,0.0001),snappedf(f*s.scale.y,0.0001),snappedf(anchor.x,0.0001),snappedf(anchor.y,0.0001)]


func _write(at: Vector2, value: String, size: int, color: Color, width := -1.0) -> void:
	_board.draw_string(_font,at,value,HORIZONTAL_ALIGNMENT_CENTER if width>0.0 else HORIZONTAL_ALIGNMENT_LEFT,width,size,color)


func _draw_board() -> void:
	_board.draw_rect(Rect2(Vector2.ZERO,SIZE),Color("0c1b2b"))
	_write(Vector2(43,51),"CHAPTER  01    /    숲 가장자리" if _forest else "CHAPTER  02    /    얼어붙은 고개",23,TEAL)
	_write(Vector2(42,106),"숲 마물의 발걸음과 공격" if _forest else "설원 마물의 발걸음과 공격",42,INK)
	for h: int in 4:
		var at := Vector2(789+h*157,42)
		var active := h==_heading
		_board.draw_rect(Rect2(at,Vector2(139,57)),Color("285068") if active else Color("142b40"))
		_write(at+Vector2(0,38),CAPTIONS[h],27,TEAL if active else Color("82a1ac"),139)
	var hit := _tick>=_walk and (not _forest or _tick<_walk+RETREAT)
	_write(Vector2(1424,82),"타격" if hit else "이동",30,GOLD if hit else TEAL,126)
	for i: int in _entries.size():
		var unit: Dictionary = _entries[i]
		var pos := Vector2(42+305*(i%5),143+353*(i/5))
		var m: Monster = unit.mob
		var s := m._sprite
		var tex := s.sprite_frames.get_frame_texture(s.animation,s.frame)
		var size := Vector2(tex.get_size())
		var f := minf(157.0*s.pixel_size/m.visual_height,217.0/size.x)
		var stretch := Vector2(s.scale.x,s.scale.y)
		var dims := size*f*stretch
		var offset := Vector2(s.offset.x,-s.offset.y)*stretch*f
		var at := pos+Vector2(147,251)
		var track := clampf(float(_tick)/_walk,0,1)-0.5
		at += HEADINGS[_heading]*track*Vector2(32,33)
		_board.draw_rect(Rect2(pos,Vector2(292,340)),Color("1c344c") if not hit else Color("273747"))
		_write(pos+Vector2(17,34),(("기존" if i<5 else "신규") if _forest else "2-%d" % (i+1)),21,Color("90b6ce"))
		_board.draw_set_transform(at,0.0,Vector2(1.0,0.22))
		_board.draw_circle(Vector2.ZERO,64.0,Color("0b1d2f"))
		_board.draw_set_transform(at,0.0,Vector2(-1 if s.flip_h else 1,1))
		if s.flip_h:
			offset.x *= -1
		_board.draw_texture_rect(tex,Rect2(offset-dims*0.5,dims),false)
		_board.draw_set_transform(Vector2.ZERO)
		_write(pos+Vector2(0,315),unit.name,26,INK,292)
	_board.draw_rect(Rect2(42,865,1512,5),Color("213b50"))
	_board.draw_rect(Rect2(42,865,1512.0*(_heading+float(_tick)/_ticks)/4.0,5),GOLD if hit else TEAL)
