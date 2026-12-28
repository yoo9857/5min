## 전투 HUD + 직업 선택 / 성장 카드 / 일시정지 / 결과 화면.
## 게임 로직을 모르고, Events 를 듣고 화면만 그린다. 버튼 결과는 신호로 돌려준다.
## 이 파일은 조립과 길잡이만 한다. 화면 조각은 game/ui/hud/ (docs/HUD_LAYOUT.md 「코드 나눔」):
##   header 머리줄(시간 · 마법진 · 골드 · 다음 적 · 보스 · 미니맵) / build_bar 타워 설치 판 / hero 용사 쪽(조이스틱 · 머리 위 막대 · 기술 버튼)
##   / notices 전장 안내(띠 · 관문 경고) / modal 창 틀 + upgrade · pause · details · result 창 내용 / HudKit 공용 꾸밈.
## Events 는 여기서만 듣고 조각에 넘긴다 — 한 신호가 여러 조각을 바꿀 때(골드 · 보스 · 무한 모드) 순서가 한곳에 보이고,
## Hud 가 사라지면 연결도 같이 사라진다. 조각끼리는 부르지 않는다. 예외: notices 는 header · hero 의 자리를 읽어 피해 놓이고, modal 은 조이스틱을 놓는다.
## 화면 틀: 머리줄 · 조작부는 안전 영역(노치 · 홈 바 안쪽, apply_safe_margins) 안에 놓고, 모달의 어두운 덮개만 화면 끝까지 덮는다.
## 배치 구역은 layout_zones() 가 실제 컨트롤에서 읽어 돌려준다 → 와이어프레임(HudWireframe, 전투 중 F3) · 겹침 테스트 · docs/HUD_LAYOUT.md 가 같은 값을 본다.
## 겹침 순서(z) = 만든 순서라서 _ready 는 조각들의 노드를 정해진 순서대로 끼워 넣는다.
class_name Hud
extends CanvasLayer

signal class_chosen(class_id: String)
signal upgrade_chosen(card: Dictionary)
signal restart_requested
signal lobby_requested
signal raid_ready_requested
signal raid_quit_requested
signal build_requested(tower_id: String)
## 설치 판에서 타워를 골랐다 (빈 문자열 = 고르기 취소). 전투가 사거리 미리 보기와 설명을 준다
signal build_selected(tower_id: String)
signal resume_requested
signal pause_requested
signal details_requested
signal skill_requested(slot: int)
## 시전이 끝나 기술이 발동하는 순간
signal skill_fired(slot: int)

## 전투(battle.gd)가 쓰는 값
const TOWER_ICON := HudKit.TOWER_ICON
const DETAILS_NONE := HudDetailsSheet.DETAILS_NONE
const Slices := preload("res://core/slices.gd")
const BattleLive := preload("res://game/ui/hud/battle_live.gd")
const Frame := preload("res://game/ui/hud/hud_frame.gd")

## 무한 모드 「긴 밤」 (battle 이 add_child 전에 정한다): 시간은 위로 세고 "고리 n" · 다음 고리까지 · 신기록 알림 · 결과 화면이 다르다
var endless := false
var click_fx: ClickFx
var header: HudHeader
var build_bar: HudBuildBar
var hero: HudHeroDock
var notices: HudNotices
var modal: HudModal
var upgrade: HudUpgradeSheet
var pause: HudPauseSheet
var details: HudDetailsSheet
var result: HudResultSheet
var _root: Control
var _theme: Theme
var _safe_frame: Control
var _play_layer: Control
var _wireframe: HudWireframe
## 전투의 반응: 날아드는 금화 · 마지막 10초 · 위험할 때의 가장자리 · 보스 등장 (battle_live.gd)
var _live: BattleLive
var _safe := {}
var _cleared := false
var _ring_now := 1
var _record_told := false
var _raid := false


func _init() -> void:
	header = HudHeader.new()
	build_bar = HudBuildBar.new()
	hero = HudHeroDock.new()
	notices = HudNotices.new()
	notices.setup(header, hero)
	modal = HudModal.new()
	upgrade = HudUpgradeSheet.new(modal)
	pause = HudPauseSheet.new(modal)
	details = HudDetailsSheet.new(modal)
	result = HudResultSheet.new(modal)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_theme = UiTheme.get_theme()
	root.theme = _theme
	_root = root
	add_child(root)
	click_fx = ClickFx.attach(root)
	set_process(false)
	Slices.build([_build_frame, _build_head, _build_dock, _build_modal, _connect_parts])


func _build_frame() -> void:
	var root := _root
	_live = BattleLive.new(header, build_bar)
	root.add_child(_live.edge)
	build_bar.make_yard(root)
	_safe_frame = Control.new()
	_safe_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_safe_frame)
	_play_layer = Control.new()
	_play_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_frame.add_child(_play_layer)
	_play_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.make_joystick(_play_layer)
	notices.make_warn_layer(_play_layer)
	hero.make_head_marks(_play_layer)
	notices.make_band(_play_layer)


func _build_head() -> void:
	header.build(_safe_frame, endless)
	_play_layer.resized.connect(notices.place_banner)


func _build_dock() -> void:
	hero.make_skill_buttons(_play_layer)
	build_bar.build(_play_layer)
	_safe_frame.add_child(_live)
	hero.place_skill_buttons()
	build_bar.apply_build_state()
	apply_safe_margins(SafeArea.margins(get_viewport()))
	get_viewport().size_changed.connect(func() -> void: apply_safe_margins(SafeArea.margins(get_viewport())))


func _build_modal() -> void:
	var root := _root
	modal.build(root, _play_layer, hero)
	modal.overlay.visibility_changed.connect(_clear_stage)
	_wireframe = HudWireframe.new()
	_wireframe.visible = false
	root.add_child(_wireframe)


func _connect_parts() -> void:
	set_process(true)
	header.details_requested.connect(details_requested.emit)
	header.pause_requested.connect(pause_requested.emit)
	header.minimap_moved.connect(notices.place_banner)
	header.foe_changed.connect(_match_slots)
	build_bar.build_requested.connect(build_requested.emit)
	build_bar.build_selected.connect(build_selected.emit)
	hero.skill_requested.connect(skill_requested.emit)
	hero.skill_fired.connect(skill_fired.emit)
	modal.class_chosen.connect(class_chosen.emit)
	modal.upgrade_chosen.connect(upgrade_chosen.emit)
	modal.upgrade_chosen.connect(_feel.bind("card").unbind(1))
	Events.tower_built.connect(_feel.bind("tower").unbind(2))
	Events.ground_shook.connect(_feel.bind("shake").unbind(2))
	Buzz.wake()
	modal.restart_requested.connect(restart_requested.emit)
	modal.lobby_requested.connect(lobby_requested.emit)
	modal.resume_requested.connect(resume_requested.emit)
	result.raid_ready_requested.connect(raid_ready_requested.emit)
	pause.raid_quit_requested.connect(raid_quit_requested.emit)

	Events.time_changed.connect(_on_time)
	Events.endless_changed.connect(_on_endless)
	Events.ring_started.connect(_on_ring)
	if endless:
		notices.watch_night()
	Events.gold_changed.connect(_on_gold)
	Events.build_failed.connect(_build_notice)
	Events.tower_built.connect(func(tower_id: String, _site: int) -> void: _build_notice(build_bar.built_message(tower_id)))
	Events.battle_ended.connect(_on_battle_ended)
	Events.hero_spawned.connect(func(class_id: String) -> void: result.hero = class_id)
	Events.circle_hp_changed.connect(_on_circle_hp)
	Events.player_hp_changed.connect(_on_player_hp)
	Events.wave_started.connect(_on_wave_started)
	Events.gate_warning.connect(_on_gate_warning)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_hp_changed.connect(_on_boss_hp)
	Events.showdown_started.connect(func(monster_id: String) -> void: notices.show_note(T.t("battle.showdown", [T.foe(header.stage_id, monster_id)]), T.t("battle.showdown_note")))
	Events.battle_unrecorded.connect(func() -> void: notices.show_note(T.t("battle.unrecorded"), T.t("battle.unrecorded_note")))
	Events.showdown_won.connect(func() -> void: notices.show_banner(T.t("battle.boss_down")))


## 손에 오는 울림 (HUD 가 사라지면 이어 둔 것도 함께 끊긴다)
func _feel(what: String) -> void:
	Buzz.mark(what)


## 무한 모드의 상황판을 미니맵 아래에 (Battle 이 NightWatch 를 세운 뒤)
func watch(night: NightWatch) -> void:
	var strip := preload("res://game/ui/hud/night_strip.gd").new()
	strip.night = night
	_play_layer.add_child(strip)
	var place := func() -> void:
		if header.minimap != null:
			strip.follow(header.minimap.get_rect())
	header.minimap_moved.connect(place)
	place.call()


## 설치 칸의 화살표는 다음 무리를, 더 올 무리가 없으면 싸우고 있는 보스를 겨눈다
func _match_slots(stage: String, role: String) -> void:
	build_bar.versus(stage, role if role != "" else header.boss_role)


## 전투가 HUD 를 트리에 붙인 직후, 첫 전투 신호를 보내기 전에 전환한다.
func set_raid() -> void:
	if _raid:
		return
	_raid = true
	header.set_raid()
	hero.set_raid()
	_fit_shape()
	notices.place_banner()


## 설치 문구가 보스의 머리와 치켜든 앞발을 덮지 않도록 조작부에서 알린다.
func _build_notice(message: String) -> void:
	if _raid:
		build_bar.raid_notice(message)
	else:
		notices.show_banner(message)


## 레이드의 패턴 판에 지금 할 일을 (raid_cue.gd). until = 회차 안에서 끝나는 시각
func raid_cue(what: String, until: float, step := 0) -> void:
	header.cue.tell(what, until, step)


func raid_clock(timeline: RaidTimeline) -> void:
	header.raid_clock(timeline)


func raid_receipt(receipt: Dictionary) -> void:
	result.raid_receipt(receipt)


## 결과 기록이 끝났다 (Battle._on_reported): 광고 보상 제안을 결과 창으로 (docs/ADS.md)
func ad_offer(offer: Variant) -> void:
	result.ad_offer(offer)


## 결과 기록의 답 (Backend.report_battle): 광고 보상 제안 · 끊겨서 대기 · 거절을 결과 창 보상 묶음에
func reported(r: Dictionary) -> void:
	result.reported(r)


## 머리줄 · 조작부를 안전 영역 안으로 들인다 (위 · 아래 · 왼쪽 · 오른쪽 여백, 캔버스 좌표). 모달 덮개는 그대로 화면 전체
func apply_safe_margins(screen_safe: Dictionary) -> void:
	var safe := _fit_root(screen_safe)
	_safe_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_frame.offset_left = float(safe.get("left", 0.0))
	_safe_frame.offset_top = float(safe.get("top", 0.0))
	_safe_frame.offset_right = -float(safe.get("right", 0.0))
	_safe_frame.offset_bottom = -float(safe.get("bottom", 0.0))
	_safe = safe
	_fit_shape()


## 가로 화면: HUD 뿌리를 통째로 키우고 그만큼 좁은 자리에 놓는다 (hud_frame.gd). 돌려주는 값 = HUD 안의 좌표로 바꾼 안전 여백
func _fit_root(safe: Dictionary) -> Dictionary:
	var view := get_viewport().get_visible_rect().size
	var k := Frame.zoom(view)
	if is_equal_approx(k, 1.0):
		if _root.scale != Vector2.ONE:
			_root.scale = Vector2.ONE
			_root.theme = _theme
			_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return safe
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.scale = Vector2.ONE * k
	_root.position = Vector2.ZERO
	_root.size = view / k
	_root.theme = Frame.sharp_theme(_theme, get_viewport().get_oversampling() * k)
	var inner := {}
	for side: String in safe:
		inner[side] = float(safe[side]) / k
	return inner


## 조각들을 화면 모양에 맞춘다 (자리는 조각마다 스스로 안다): 기술 칸 · 안내는 건설 터를 피한다
func _fit_shape() -> void:
	var wide := ScreenMode.landscape(self)
	build_bar.fit(wide, _safe, _play_layer.size)
	header.fit(wide)
	hero.refit_skills(build_bar.area())
	notices.fit(wide, build_bar.area())
	_live.fit(wide)
	if modal.overlay != null:
		modal.refit()
		_clear_stage()


## 가로 화면에서 창이 열리면 HUD 를 모두 걷어 창 하나만 남긴다 (세로는 머리줄 · 받침이 어둡게 남는다)
func _clear_stage() -> void:
	var clear := ScreenMode.landscape(self) and modal.is_open()
	if clear == _cleared:
		return
	_cleared = clear
	_safe_frame.visible = not clear
	build_bar.yard.visible = not clear


## 매 프레임: 안내 띠 흐려짐 → 와이어프레임 → 마법진 깜빡임 → 관문 경고 → 머리 위 막대 → 기술 진행 → 보스 줄 숨김 → 카드 자동 선택.
## step = 멈춘 동안 0 (카드 고르기 · 기술 시간만 delta 로 흐른다)
func _process(delta: float) -> void:
	var step := 0.0 if get_tree().paused else delta
	notices.fade(step)
	if _raid:
		build_bar.fade_notice(step)
	if _wireframe.visible:
		_wireframe.show_zones(layout_zones())
	header.pulse(step)
	notices.update_warnings(step)
	hero.update_head_bar(modal.is_open(), build_bar.hint.position.y if _raid else 0.0)
	hero.update_skill_runs(delta)
	hero.update_auto_skills()
	header.tick_boss(step)
	upgrade.tick(delta / maxf(Engine.time_scale, 0.01))


func _on_time(remaining: float, total: float) -> void:
	header.on_time(remaining, total)


## 무한 모드: 머리줄은 버틴 시간 · 고리, 내 최고를 처음 넘는 순간 "신기록!" 띠
func _on_endless(elapsed: float, ring: int, ring_left: float) -> void:
	_ring_now = ring
	header.show_endless(elapsed, ring, ring_left)
	var best := Profile.endless_best_sec()
	if not _record_told and best > 0.0 and elapsed > best:
		_record_told = true
		notices.show_banner(T.t("endless.new_record"))


func _on_ring(ring: int) -> void:
	_ring_now = ring
	notices.on_ring(ring)


func _on_wave_started(text: String) -> void:
	if _raid:
		return
	notices.on_wave_started(text, endless, _ring_now)


func _on_gold(gold: int) -> void:
	build_bar.on_gold(gold)


func _on_circle_hp(current: float, maximum: float) -> void:
	header.on_circle_hp(current, maximum)


func _on_player_hp(current: float, maximum: float) -> void:
	hero.on_player_hp(current, maximum)


func _on_gate_warning(warnings: Array[Dictionary], lead_sec: float) -> void:
	notices.on_gate_warning(warnings, lead_sec, _raid)


## 보스가 나오면 경고 띠 → 머리줄의 보스 이름 + 체력 막대 (미니맵 · 안내 띠가 그 아래로 내려간다)
func _on_boss_spawned(monster_id: String) -> void:
	if not _raid:
		notices.show_banner(T.t("wave.boss"), true)
	header.on_boss_spawned(monster_id)


func _on_boss_hp(current: float, maximum: float) -> void:
	header.on_boss_hp(current, maximum)


func _on_battle_ended(victory: bool, reason: String, summary: Dictionary) -> void:
	upgrade.cancel()
	_safe_frame.hide()
	build_bar.yard.hide()
	result.show(victory, reason, summary)


func set_skill(slot: int, title: String, icon: Texture2D = null) -> void:
	if not _raid:
		hero.set_skill(slot, title, icon)


func set_skill_cooldown(slot: int, remain: float, total: float) -> void:
	hero.set_skill_cooldown(slot, remain, total)


## 기술을 쓴다 (화면 표시): cast_sec 동안 시전 → 발동(skill_fired) → cooldown_sec 쿨타임. 시전 · 쿨타임 중이거나 없는 칸이면 false
func start_skill(slot: int, title: String, cast_sec: float, cooldown_sec: float) -> bool:
	return not _raid and hero.start_skill(slot, title, cast_sec, cooldown_sec)


func is_casting() -> bool:
	return hero.is_casting()


func is_skill_busy(slot: int) -> bool:
	return hero.is_skill_busy(slot)


func skill_rect(slot: int) -> Rect2:
	return hero.skill_rect(slot)


func show_class_select(classes: Dictionary) -> void:
	modal.show_class_select(classes)


func show_minimap(layout: MapLayout, cam_back: float) -> void:
	header.show_minimap(layout, cam_back, _play_layer)


func toggle_minimap() -> void:
	header.toggle_minimap()


func is_minimap_big() -> bool:
	return header.is_minimap_big()


func show_build_bar(basic: Array[Dictionary], heroes: Array, hero_slots: int) -> void:
	build_bar.show_build_bar(basic, heroes, hero_slots)


func swap_deck() -> void:
	build_bar.swap_deck()


func press_tower(at: int) -> void:
	build_bar.press(at)


func first_affordable() -> Control:
	return build_bar.first_affordable()


## 첫 판 안내 (FirstSteps): 전투 조작부와 같은 층에 — 창이 열리면 함께 가려진다
func add_guide(guide: Control) -> void:
	_play_layer.add_child(guide)


## 안내 띠 한 번
func tell(text: String) -> void:
	notices.show_banner(text)


## 안내 띠가 놓이는 줄의 아래 끝 (조작부 층의 좌표). 부제가 있든 없든 같은 자리라 그 아래 것이 튀지 않는다
func banner_bottom() -> float:
	return notices.band.position.y + HudNotices.ROW + HudNotices.SUB


func is_special_deck() -> bool:
	return build_bar.is_special_deck()


func has_affordable_tower() -> bool:
	return build_bar.has_affordable_tower()


func set_build_available(available: bool) -> void:
	build_bar.set_build_available(available)


func is_build_ready() -> bool:
	return build_bar.is_build_ready()


func set_build_reason(reason: String) -> void:
	build_bar.set_build_reason(reason)


func set_build_info(text: String) -> void:
	build_bar.set_build_info(text)


func selected_tower() -> String:
	return build_bar.selected_tower()


func is_short(tower_id: String) -> bool:
	return build_bar.is_short(tower_id)


func show_upgrade(cards: Array, auto_pick_sec: float) -> void:
	upgrade.show(cards, auto_pick_sec)


func show_pause() -> void:
	pause.show(header.time_label.text, header.circle_row.percent(), endless, _ring_now, _raid)


func show_details(sections: Array[Dictionary]) -> void:
	details.show(sections)


func show_fatal(msg: String) -> void:
	modal.show_fatal(msg)


func show_stage_title(id: String) -> void:
	if not _raid:
		notices.show_stage_title(id)


func warning_area() -> Rect2:
	return notices.warning_area()


func next_wave_text() -> String:
	return header.next_wave_text()


func is_boss_bar_shown() -> bool:
	return header.is_boss_bar_shown()


static func format_gold(gold: int) -> String:
	return HudKit.gold(gold)


## 화면 배치 구역 (전체 화면 좌표). 실제 컨트롤에서 읽으므로 화면과 어긋날 수 없다.
## 모달이 열려 있으면 모달 안의 줄(제목 · 버튼 · 막대)을, 아니면 전투 화면의 구역을 돌려준다.
## 칸 = { id, name, group, rect }. group: status(상태 표시) · alert(알림) · action(누르는 것) · area(다른 구역을 품는 넓은 영역, 겹침 검사에서 뺀다)
func layout_zones() -> Array[Dictionary]:
	if modal.is_open():
		return modal.zones()
	var zones: Array[Dictionary] = []
	var safe := _safe_frame.get_global_rect()
	zones.append(HudKit.zone("safe", "안전 영역", "area", safe))
	zones.append_array(header.zones())
	zones.append(notices.warning_zone())
	var field_top := safe.position.y + header.floor_y() * _root.scale.y
	zones.append(HudKit.zone("field", "전장 (빈 곳을 끌면 조이스틱)", "area", Rect2(safe.position.x, field_top, safe.size.x, build_bar.hint.get_global_rect().position.y - field_top)))
	zones.append(notices.banner_zone())
	zones.append_array(hero.zones())
	zones.append_array(build_bar.zones(safe))
	return zones


## 와이어프레임 보기: OFF → OVERLAY(게임 위에 겹쳐) → BLUEPRINT(설계도 바탕) → OFF. 켜져 있는 동안 구역을 매 프레임 다시 읽는다
func cycle_wireframe() -> void:
	set_wireframe(((_wireframe.mode + 1) % HudWireframe.Mode.size()) as HudWireframe.Mode)


func set_wireframe(mode: HudWireframe.Mode) -> void:
	_wireframe.mode = mode
	_wireframe.visible = mode != HudWireframe.Mode.OFF
	_wireframe.show_zones(layout_zones())


func close_modal() -> void:
	if not _safe_frame.visible:
		_safe_frame.show()
		if not _raid:
			build_bar.yard.show()
	modal.close()


func is_modal_open() -> bool:
	return modal.is_open()


## 머리줄과 자리표(header_plan)는 서로를 붙드는 RefCounted 라, 풀어 주지 않으면 판마다 한 벌씩 남는다 (tools/verify/leak_hunt)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and header != null:
		header.plan = null
