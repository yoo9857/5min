## 전투 HUD 의 전장 안내 (Hud 가 조립한다): 위쪽 안내 띠(스테이지 이름 · 웨이브 · 설치 · 보스 · 고리 · 신기록)와 관문 경고 화살표.
## 가운데는 비워 둔다: 안내 문구는 시계 아래 띠 하나에 제목 + 부제 (자리는 header_plan.gd: 보스 때는 약점 | 띠 | 다음 적). 급한 것은 진홍, 아니면 남색 천 판.
## 관문 경고: 문이 화면 밖이면 그쪽 가장자리에 화살표 + 관문 이름 알약. 문이 보이면 전장의 문이 빛나고, 펼친 지도에서는 지도 안의 표시만 쓴다.
## 전장 위에 뜨는 작은 글자(예고 · 관문 이름 · 설치 안내)는 천 쪽지 위에 쓴다 (HudKit.pill).
class_name HudNotices
extends RefCounted

## 안내 띠: 한 줄 · 부제가 더하는 높이 · 글자 크기 · 글과 양끝 사이
const ROW := 51.0
const SUB := 27.0
const BANNER_FONT := 26
const SUB_FONT := 17
const BANNER_PAD := 40.0
const OPEN_SEC := 0.22
const BANNER_SEC := 2.5
const WARN_LINGER_SEC := 2.0
const WARN_EDGE_MARGIN := 40.0
const WARN_TOP_GAP := 36.0
const WARN_TAG_FONT := 22
const GATE_MARK := preload("res://game/ui/gate_mark.gd")
## 무한 모드: 고리 띠와 웨이브 띠가 이 안에 겹치면 한 줄로 (밀리초, 실제 시간)
const RING_MERGE_MSEC := 600
const Frame := preload("res://game/ui/hud/hud_frame.gd")
## 가로: 위쪽 관문 표시가 띠 · 쪽지 옆으로 비켜서는 거리 · 미니맵과의 틈
const WIDE_BESIDE := 44.0
const MAP_CLEAR := 20.0

var warn_layer: Control
## 떠 있는 관문 경고: { id, position, t, arrow, tag, opening }
var warnings: Array[Dictionary] = []
var band: Control
var banner: Label
var subtitle: Label
var banner_t := 0.0
var _intro := false
## 시작 띠의 부제에 관문 · 웨이브 대신 적을 이 판의 이기는 법 (첫 판 · 보스까지 잡아야 하는 판)
var _goal := ""
var _intro_gate := ""
var _gate_banner := false
## 고리 띠를 띄운 때 (같은 때 웨이브 띠가 오면 한 줄로 합친다)
var _ring_banner_msec := -100000
## 긴 밤: 지금 고리, 띠로 알린 변이의 겹친 수 (줄었으면 아문 것)
var _ring := 1
## 열려 있는 틈의 자리: 눈앞에 하나라도 있으면 관문 예고는 화살표로만 알린다 (띠가 틈의 장면을 가리지 않게)
var _open_rifts: Array[String] = []
var _scarred: Dictionary[String, int] = {}
var _play_layer: Control
var _header: HudHeader
var _hero: HudHeroDock
## 설치 판이 차지하는 네모 (조작 층 좌표)
var _bar := Rect2()
var _wide := false
var _alert := false
var _unfold: Tween


## 머리줄(미니맵 · 보스 줄) 과 용사 쪽(기술 버튼)을 피해 놓이므로 둘을 안다
func setup(header: HudHeader, hero: HudHeroDock) -> void:
	_header = header
	_hero = hero


## 화면 모양이 바뀌었다. bar = 설치 판의 네모
func fit(wide: bool, bar: Rect2) -> void:
	_wide = wide
	_bar = bar
	place_banner()


func make_warn_layer(play_layer: Control) -> void:
	_play_layer = play_layer
	warn_layer = Control.new()
	warn_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	warn_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_layer.add_child(warn_layer)


func make_band(play_layer: Control) -> void:
	band = Control.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	band.visible = false
	band.draw.connect(_draw_band)
	play_layer.add_child(band)
	banner = HudKit.plain("", BANNER_FONT, Color("fff5de"))
	band.add_child(banner)
	subtitle = HudKit.plain("", SUB_FONT, Color("ffe0a8"))
	band.add_child(subtitle)


func _draw_band() -> void:
	HudPlate.paint(band, "wine" if _alert else "navy", Rect2(Vector2.ZERO, band.size))
	for x: float in [17.0, band.size.x - 17.0]:
		HudPlate.stud(band, Vector2(x, band.size.y * 0.5), 12.0)


## 안내 띠가 BANNER_SEC 동안 떠 있다가 흐려진다 (step = 멈추면 0)
func fade(step: float) -> void:
	if banner_t > 0.0:
		banner_t = maxf(0.0, banner_t - step)
		band.modulate.a = smoothstep(0.0, 0.55, banner_t)
		band.visible = banner_t > 0.0


## 띠는 가운데에서 양옆으로 펴지며 나타난다
func show_banner(text: String, alert := false) -> void:
	if text.strip_edges().is_empty():
		return
	_intro = false
	_gate_banner = false
	subtitle.text = ""
	banner.text = text
	banner_t = BANNER_SEC
	band.visible = true
	band.modulate.a = 1.0
	_alert = alert
	place_banner()
	if _unfold != null:
		_unfold.kill()
	_unfold = band.create_tween()
	_unfold.tween_property(band, "scale", Vector2.ONE, OPEN_SEC).from(Vector2(0.55, 0.9)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 제목 + 부제 띠 (마지막 결전 · 긴 밤)
func show_note(text: String, note: String, alert := true) -> void:
	show_banner(text, alert)
	subtitle.text = note
	place_banner()


## 제목과 부제를 같은 띠 안에 고정한다. 글이 길면 띠가 정해진 폭까지 넓어지고, 그래도 길면 글자를 줄인다.
func place_banner() -> void:
	if _header.plan == null or _header.home.size.x <= 0.0:
		return
	subtitle.visible = not subtitle.text.is_empty()
	banner.add_theme_font_size_override("font_size", BANNER_FONT)
	subtitle.add_theme_font_size_override("font_size", SUB_FONT)
	var need := maxf(HudKit.text_width(banner), HudKit.text_width(subtitle) if subtitle.visible else 0.0) + BANNER_PAD * 2.0
	var seat := _header.plan.band_rect(need, ROW + (SUB if subtitle.visible else 0.0))
	band.position = seat.position.round()
	band.size = seat.size
	band.pivot_offset = seat.size * 0.5
	banner.position = Vector2(0.0, 1.0)
	banner.size = Vector2(seat.size.x, ROW - 2.0)
	subtitle.position = Vector2(0.0, ROW - 11.0)
	subtitle.size = Vector2(seat.size.x, SUB + 4.0)
	for line: Label in [banner, subtitle]:
		var room := seat.size.x - BANNER_PAD * 2.0
		var px := line.get_theme_font_size("font_size")
		while px > HudKit.MIN_FONT and HudKit.text_width(line) > room:
			px -= 1
			line.add_theme_font_size_override("font_size", px)
	band.queue_redraw()


func show_stage_title(id: String) -> void:
	var stage: Dictionary = GameDB.stages[id]
	show_banner("%s   %s" % [GameDB.stage_code(id), T.data("stage", id, "name", str(stage["name"]))])
	_intro = true
	_goal = T.t("battle.defend") if id == "forest_1" else (T.t("battle.goal_boss") if GameDB.must_beat_boss(id) else "")
	_intro_gate = ""


## 무한 모드 고리가 바뀐 띠 (곧이어 오는 웨이브 띠와 한 줄로 합친다). 부제 = 이 고리의 마물이 얼마나 단단한가
func on_ring(ring: int) -> void:
	_ring_banner_msec = Time.get_ticks_msec()
	show_note(T.t("endless.ring", [ring]), T.t("night.power", ["%.1f" % EndlessPlan.hp_mul(ring), roundi(EndlessPlan.armor(ring))]), false)


## 긴 밤의 일들을 띠와 화살표로 (NightWatch 의 신호). 람다로 이으면 이 객체가 판이 끝난 뒤에도 살아남으므로 함수로 잇는다
func watch_night() -> void:
	Events.rift_stirred.connect(_on_rift_stirred)
	Events.rift_opened.connect(_on_rift_opened)
	Events.rift_closed.connect(_on_rift_closed)
	Events.night_scarred.connect(_on_scarred)
	Events.night_hardened.connect(_on_hardened)
	Events.ring_started.connect(_on_ring_number)


func _on_ring_number(ring: int) -> void:
	_ring = ring


func _on_rift_stirred(world: Dictionary, gate: String, lead: float) -> void:
	show_note(T.t("night.stir"), "%s  ·  %s" % [T.t("night.world.%s.name" % world["id"]), T.t("night.open_note")])
	if _header.minimap != null:
		_header.minimap.tint_gate(gate, Color(str(world["color"])))
	_point_to(gate, lead + float(GameDB.bal("endless.rift.window_sec", 30.0)))
	if not warnings.is_empty():
		(warnings.back()["tag"] as Label).add_theme_color_override("font_color", Color(str(world["color"])).lightened(0.35))


## 틈이 눈앞에서 열리면 그 장면이 곧 알림이다: 띠로 가리지 않는다. 화면 밖이면 띠로 알린다
func _on_rift_opened(world: Dictionary, gate: String, _sec: float) -> void:
	_open_rifts.append(gate)
	if _in_sight(gate):
		banner_t = minf(banner_t, 0.2)
		return
	show_note(T.t("night.open", [T.t("night.world.%s.name" % world["id"])]), T.t("night.open_note"))


func _on_rift_closed(_world: Dictionary, gate: String, sealed: bool) -> void:
	_open_rifts.erase(gate)
	for w: Dictionary in warnings:
		if w["id"] == gate:
			w["t"] = 0.0
	if sealed:
		show_note(T.t("night.sealed"), T.t("night.sealed_note", [NightWatch.seal_gold(_ring)]), false)


func _on_scarred(world: Dictionary, stacks: int) -> void:
	var id := str(world["trait"])
	var habit := T.t("night.trait.%s.name" % id)
	if int(_scarred.get(id, 0)) > stacks:
		show_note(T.t("night.healed", [habit]), T.t("night.healed_note"), false)
	else:
		show_note(T.t("night.scarred", [habit]), T.t("night.trait.%s.note" % id))
	_scarred[id] = stacks


func _on_hardened(strike: String, _level: int) -> void:
	show_note(T.t("night.hardened", [T.t("night.strike." + strike)]), T.t("night.hardened_note"))


func _in_sight(gate: String) -> bool:
	var layout := _header.minimap.field() if _header.minimap != null else null
	var cam := band.get_viewport().get_camera_3d() if band.is_inside_tree() else null
	if layout == null or cam == null:
		return false
	var p := layout.gate_position(gate)
	return cam.is_position_in_frustum(Vector3(p.x, layout.height_at(p) + 2.0, p.y))


## 틈이 화면 밖이면 그쪽 가장자리에 화살표를 띄운다
func _point_to(gate: String, sec: float) -> void:
	var layout := _header.minimap.field() if _header.minimap != null else null
	if layout == null:
		return
	var p := layout.gate_position(gate)
	on_gate_warning([{ "id": gate, "name": layout.gate_name(gate), "text_id": layout.gate_text(gate), "position": Vector3(p.x, layout.height_at(p), p.y) }], sec, true)


func on_wave_started(text: String, endless: bool, ring: int) -> void:
	if endless and Time.get_ticks_msec() - _ring_banner_msec < RING_MERGE_MSEC:
		show_note("%s  ·  %s" % [T.t("endless.ring", [ring]), text], subtitle.text, false)
		return
	if _intro and banner_t > 0.0:
		subtitle.text = text if _intro_gate.is_empty() else "%s   ·   %s" % [_intro_gate, text]
		if not _goal.is_empty():
			subtitle.text = _goal
		_intro = false
		place_banner()
		return
	show_banner(text)


func on_gate_warning(new_warnings: Array[Dictionary], lead_sec: float, arrows_only := false) -> void:
	if new_warnings.is_empty():
		return
	var opening := _intro and new_warnings.size() == 1 and lead_sec <= 0.0 and banner_t > 0.0
	var first := _gate_name(new_warnings[0])
	if opening:
		_intro_gate = first
	elif not arrows_only and not _open_rifts.any(_in_sight):
		show_banner(T.t("wave.all") if new_warnings.size() > 1 else T.t("wave.from", [first]), true)
		_gate_banner = true
	for w: Dictionary in new_warnings:
		var arrow := GATE_MARK.new()
		var tag := HudKit.pill(_gate_name(w), WARN_TAG_FONT)
		tag.add_theme_color_override("font_color", HudKit.NOTICE_COLOR)
		warn_layer.add_child(arrow)
		warn_layer.add_child(tag)
		tag.reset_size()
		var id := str(w.get("id", ""))
		if _header.minimap != null:
			_header.minimap.mark_gate(id, true)
		warnings.append({ "id": id, "position": w["position"], "t": lead_sec + WARN_LINGER_SEC,
				"arrow": arrow, "tag": tag, "opening": opening })
	update_warnings(0.0)


func _gate_name(warning: Dictionary) -> String:
	return T.data("gate", str(warning.get("text_id", warning.get("id", ""))), "name", str(warning["name"]))


## 경고 화살표가 머물 수 있는 화면 영역: 위 HUD 와 아래 타워 버튼 자리를 뺀 안쪽
func warning_area() -> Rect2:
	var full := warn_layer.get_rect()
	var top := (_header.bottom if _wide else _header.plan.sides_end()) + (0.0 if _wide else WARN_TOP_GAP)
	var bottom_gap := full.size.y - _bar.position.y + HudBuildBar.BUILD_HINT_GAP + HudBuildBar.BUILD_HINT_HEIGHT
	var area := Rect2(full.position.x, full.position.y + top, full.size.x, full.size.y - top - bottom_gap)
	return area.grow(-WARN_EDGE_MARGIN)


## 문이 보이면 전장의 문이 빛난다. 입장 부제와 펼친 지도에서는 지도 안의 표시만 쓴다.
func update_warnings(delta: float) -> void:
	if warnings.is_empty():
		return
	var cam := warn_layer.get_viewport().get_camera_3d()
	var field := warning_area()
	var rect := field
	if banner_t > 0.0 and not _wide:
		rect = rect.grow_side(SIDE_TOP, -maxf(0.0, band.get_rect().end.y + WARN_EDGE_MARGIN + HudKit.ROW_GAP - rect.position.y))
	var center := warn_layer.size * 0.5
	var offscreen := false
	var minimap_big := _header.is_minimap_big()
	for w: Dictionary in warnings.duplicate():
		w["t"] = float(w["t"]) - delta
		var arrow: GATE_MARK = w["arrow"]
		var tag: Label = w["tag"]
		if float(w["t"]) <= 0.0 or cam == null:
			if _header.minimap != null:
				_header.minimap.mark_gate(w["id"], false)
			arrow.queue_free()
			tag.queue_free()
			warnings.erase(w)
			continue
		var world: Vector3 = w["position"]
		var on_screen := not cam.is_position_behind(world) and field.has_point(Frame.local(warn_layer, cam.unproject_position(world)))
		offscreen = offscreen or not on_screen
		arrow.visible = not (on_screen or minimap_big or w["opening"])
		tag.visible = arrow.visible and not (_gate_banner and banner_t > 0.0 and warnings.size() == 1)
		if not arrow.visible:
			continue
		var view := cam.to_local(world)
		var dir := Vector2(view.x, -view.y).normalized()
		var limit := Vector2(rect.end.x if dir.x > 0.0 else rect.position.x, rect.end.y if dir.y > 0.0 else rect.position.y)
		var reach := (limit - center).abs() / dir.abs().max(Vector2(0.001, 0.001))
		var pos := center + dir * minf(reach.x, reach.y)
		var side := reach.x < reach.y
		for btn: SkillButton in _hero.skill_buttons:
			if btn.visible and pos.x + WARN_EDGE_MARGIN >= btn.position.x:
				pos.y = minf(pos.y, btn.position.y - WARN_EDGE_MARGIN - HudKit.ROW_GAP)
		arrow.point_toward(dir)
		arrow.position = pos
		var inset := tag.size * 0.5 + Vector2.ONE * (GATE_MARK.RADIUS + HudKit.ROW_GAP)
		var shift := Vector2(signf(dir.x) * inset.x, 0.0) if side else Vector2(0.0, signf(dir.y) * inset.y)
		tag.position = (pos - shift - tag.size * 0.5).clamp(rect.position, rect.end - tag.size)
		if _wide:
			_place_wide(arrow, tag, dir)
		arrow.modulate.a = 0.84 + 0.16 * sin(float(w["t"]) * 8.0)
		tag.modulate.a = minf(1.0, float(w["t"]) * 3.0)
	if _gate_banner:
		band.visible = banner_t > 0.0 and (offscreen or minimap_big)


## 가로 화면: 위쪽 관문 표시는 안내 띠 옆에 [메달 이름] 한 줄로 (가운데의 수호목을 덮지 않게), 왼쪽 위 미니맵은 피해 아래로
func _place_wide(arrow: GATE_MARK, tag: Label, dir: Vector2) -> void:
	var mid := warn_layer.size.x * 0.5
	var side := -1.0 if dir.x < 0.0 else 1.0
	var row := band.position.y + ROW * 0.5
	var beside := band.size.x * 0.5
	if _header.tags_shown():
		beside = maxf(beside, _header.next_tag.position.x + _header.next_tag.size.x - mid)
		row = maxf(row, _header.bottom + GATE_MARK.RADIUS + HudKit.ROW_GAP)
	beside += WIDE_BESIDE
	if dir.y < 0.0 and arrow.position.y < row + ROW and absf(arrow.position.x - mid) < beside + tag.size.x:
		arrow.position = Vector2(mid + side * beside, row)
		var from := arrow.position.x + side * (GATE_MARK.RADIUS + HudKit.ROW_GAP)
		tag.position = Vector2(from if side > 0.0 else from - tag.size.x, row - tag.size.y * 0.5)
	if _header.minimap == null or _header.is_minimap_big():
		return
	var map := _header.minimap.get_rect().grow(MAP_CLEAR)
	var mark := Rect2(arrow.position, Vector2.ZERO).grow(GATE_MARK.RADIUS).merge(tag.get_rect())
	if mark.intersects(map):
		var drop := map.end.y - mark.position.y
		arrow.position.y += drop
		tag.position.y += drop


## 관문 경고 화살표가 머무는 영역 (전체 화면 좌표)
func warning_zone() -> Dictionary:
	return HudKit.zone("warning", "관문 경고 화살표가 머무는 영역", "area", warn_layer.get_global_transform() * warning_area())


func banner_zone() -> Dictionary:
	return HudKit.zone("banner", "안내 문구", "alert", band.get_global_rect())
