## 전투 HUD 의 전장 안내 (Hud 가 조립한다): 위쪽 안내 띠(스테이지 이름 · 웨이브 · 설치 · 보스 · 고리 · 신기록)와 관문 경고 화살표.
## 가운데는 비워 둔다: 안내 문구는 위쪽(ui.banner_y) 띠 하나에 제목 + 부제. 펼친 지도 · 보스 줄을 피해 놓인다.
## 관문 경고: 문이 화면 밖이면 그쪽 가장자리에 화살표 + 관문 이름 알약. 문이 보이면 전장의 문이 빛나고, 펼친 지도에서는 지도 안의 표시만 쓴다.
## 전장 위에 뜨는 작은 글자(예고 · 관문 이름 · 설치 안내)는 어두운 알약 판 위에 쓴다 (HudKit.pill).
class_name HudNotices
extends RefCounted

const BANNER_ROW_HEIGHT := 56.0
const BANNER_SUB_HEIGHT := 32.0
const BANNER_FONT := 34
const BANNER_WIDTH := 540.0
const BANNER_SEC := 2.5
const WARN_LINGER_SEC := 2.0
const WARN_EDGE_MARGIN := 40.0
const WARN_TOP_GAP := 36.0
const WARN_TAG_FONT := 22
const GATE_MARK := preload("res://game/ui/gate_mark.gd")
## 무한 모드: 고리 띠와 웨이브 띠가 이 안에 겹치면 한 줄로 (밀리초, 실제 시간)
const RING_MERGE_MSEC := 600

var warn_layer: Control
## 떠 있는 관문 경고: { id, position, t, arrow, tag, opening }
var warnings: Array[Dictionary] = []
var band: ColorRect
var banner: Label
var subtitle: Label
var banner_t := 0.0
var _intro := false
var _first_defense := false
var _intro_gate := ""
var _gate_banner := false
## 고리 띠를 띄운 때 (같은 때 웨이브 띠가 오면 한 줄로 합친다)
var _ring_banner_msec := -100000
var _play_layer: Control
var _header: HudHeader
var _hero: HudHeroDock


## 머리줄(미니맵 · 보스 줄) 과 용사 쪽(기술 버튼)을 피해 놓이므로 둘을 안다
func setup(header: HudHeader, hero: HudHeroDock) -> void:
	_header = header
	_hero = hero


func make_warn_layer(play_layer: Control) -> void:
	_play_layer = play_layer
	warn_layer = Control.new()
	warn_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	warn_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_layer.add_child(warn_layer)


func make_band(play_layer: Control) -> void:
	band = ColorRect.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.material = ShaderMaterial.new()
	(band.material as ShaderMaterial).shader = preload("res://game/ui/field_banner.gdshader")
	band.visible = false
	play_layer.add_child(band)
	banner = HudKit.label("", BANNER_FONT)
	banner.add_theme_color_override("font_color", Color("fff1bf"))
	banner.add_theme_color_override("font_outline_color", Color("281729"))
	band.add_child(banner)
	subtitle = HudKit.label("", WARN_TAG_FONT)
	subtitle.add_theme_color_override("font_color", Color("ffce89"))
	band.add_child(subtitle)


## 안내 띠가 BANNER_SEC 동안 떠 있다가 흐려진다 (step = 멈추면 0)
func fade(step: float) -> void:
	if banner_t > 0.0:
		banner_t = maxf(0.0, banner_t - step)
		band.modulate.a = smoothstep(0.0, 0.55, banner_t)
		band.visible = banner_t > 0.0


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
	(band.material as ShaderMaterial).set_shader_parameter("alert", alert)
	place_banner()


## 제목과 부제를 같은 띠 안에 고정한다. 글자 수 · 안전 여백 · 펼친 지도에 따라 여백과 글꼴만 바꾼다.
func place_banner() -> void:
	var start := _header.minimap.get_rect().end.x + HudHeader.MINIMAP_GAP if _header.is_minimap_big() else HudKit.MARGIN
	var room := _play_layer.size.x - start - HudKit.MARGIN
	if room <= 0.0:
		return
	var width := minf(room, BANNER_WIDTH)
	var top := maxf(_header.boss_row.get_rect().end.y + HudKit.ROW_GAP * 2.0, _play_layer.size.y * float(GameDB.bal("ui.banner_y", 0.18)))
	subtitle.visible = not subtitle.text.is_empty()
	band.position = Vector2(start + (room - width) * 0.5, top).round()
	band.size = Vector2(width, BANNER_ROW_HEIGHT + (BANNER_SUB_HEIGHT if subtitle.visible else 0.0))
	banner.size = Vector2(width, BANNER_ROW_HEIGHT)
	subtitle.position.y = BANNER_ROW_HEIGHT - HudKit.ROW_GAP
	subtitle.size = Vector2(width, BANNER_SUB_HEIGHT)
	for line: Label in [banner, subtitle]:
		line.clip_text = true
		var px := BANNER_FONT if line == banner else WARN_TAG_FONT
		line.add_theme_font_size_override("font_size", px)
		var needed := HudKit.text_width(line)
		if needed > width * 0.8:
			line.add_theme_font_size_override("font_size", maxi(HudKit.MIN_FONT, floori(px * width * 0.8 / needed)))


func show_stage_title(id: String) -> void:
	var stage: Dictionary = GameDB.stages[id]
	show_banner("%s   %s" % [GameDB.stage_code(id), T.data("stage", id, "name", str(stage["name"]))])
	_intro = true
	_first_defense = id == "forest_1"
	_intro_gate = ""


## 무한 모드 고리가 바뀐 띠 (곧이어 오는 웨이브 띠와 한 줄로 합친다)
func on_ring(ring: int) -> void:
	_ring_banner_msec = Time.get_ticks_msec()
	show_banner(T.t("endless.ring", [ring]))


func on_wave_started(text: String, endless: bool, ring: int) -> void:
	if endless and Time.get_ticks_msec() - _ring_banner_msec < RING_MERGE_MSEC:
		show_banner("%s  ·  %s" % [T.t("endless.ring", [ring]), text])
		return
	if _intro and banner_t > 0.0:
		subtitle.text = text if _intro_gate.is_empty() else "%s   ·   %s" % [_intro_gate, text]
		if _first_defense:
			subtitle.text = T.t("battle.defend")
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
	elif not arrows_only:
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
	var bottom_gap := HudBuildBar.BUILD_BAR_HEIGHT + HudBuildBar.RAMPART_MERLON + HudBuildBar.BUILD_HINT_HEIGHT + HudBuildBar.BUILD_HINT_GAP + float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var top := _header.bottom + WARN_TOP_GAP + (HudHeader.BOSS_ROW_HEIGHT if _header.boss_row.visible else 0.0)
	var area := Rect2(full.position.x, full.position.y + top, full.size.x, full.size.y - top - bottom_gap)
	return area.grow(-WARN_EDGE_MARGIN)


## 문이 보이면 전장의 문이 빛난다. 입장 부제와 펼친 지도에서는 지도 안의 표시만 쓴다.
func update_warnings(delta: float) -> void:
	if warnings.is_empty():
		return
	var cam := warn_layer.get_viewport().get_camera_3d()
	var field := warning_area()
	var rect := field
	if banner_t > 0.0:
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
		var on_screen := not cam.is_position_behind(world) and field.has_point(cam.unproject_position(world) - warn_layer.global_position)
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
		arrow.modulate.a = 0.84 + 0.16 * sin(float(w["t"]) * 8.0)
		tag.modulate.a = minf(1.0, float(w["t"]) * 3.0)
	if _gate_banner:
		band.visible = banner_t > 0.0 and (offscreen or minimap_big)


## 관문 경고 화살표가 머무는 영역 (전체 화면 좌표)
func warning_zone() -> Dictionary:
	return HudKit.zone("warning", "관문 경고 화살표가 머무는 영역", "area", Rect2(warning_area().position + warn_layer.global_position, warning_area().size))


func banner_zone() -> Dictionary:
	return HudKit.zone("banner", "안내 문구", "alert", band.get_global_rect())
