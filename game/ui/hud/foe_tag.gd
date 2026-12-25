## 「다음 적」 알약의 얼굴과 도화선 (HudHeader 가 가로 · 세로 모두에 쓴다): 왼쪽에 다음에 올 몬스터, 아래에 다가올수록 줄어드는 선.
extends Control

## 다음에 올 적이 바뀌었다 (role "" = 없음)
signal foe_changed(stage: String, role: String)

## 얼굴 오른쪽 아래에 겹치는 속성 메달의 크기 (얼굴에 견준 몫)
const MEDAL := 0.56
const FACE_LEFT := 12.0
const FUSE_INSET := 22.0
var face := TextureRect.new()
var medal := ElementMedal.new()
var px := 42.0
var _stage := ""
var _foe := ""
var _share := 1.0
var _soon := false


func _init(line: Label) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(face)
	face.add_child(medal)
	line.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	place(px)
	hide()


## 얼굴 크기
func place(face_px: float) -> void:
	px = face_px
	face.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	face.offset_left = FACE_LEFT
	face.offset_right = FACE_LEFT + px
	face.offset_top = -px * 0.5
	face.offset_bottom = px * 0.5
	medal.size = Vector2.ONE * px * MEDAL
	medal.position = Vector2.ONE * px - medal.size * 0.86


## 다음에 올 적 (role = 몬스터 id, 빈 글자 = 더 없음)과 남은 시간 비율
func next(stage: String, role: String, share: float, soon: bool) -> void:
	share = clampf(share, 0.0, 1.0)
	if soon != _soon or absf(share - _share) * size.x >= 0.5:
		_share = share
		_soon = soon
		queue_redraw()
	if role == _foe and stage == _stage:
		return
	_foe = role
	_stage = stage
	var path := "res://art/sprites/%s/frame_00.png" % GameDB.FROST.sprite(stage, role)
	face.texture = load(path) as Texture2D if role != "" and ResourceLoader.exists(path) else null
	visible = face.texture != null
	medal.of(str(GameDB.foe_def(stage, role).get("element", "")) if visible else "")
	foe_changed.emit(stage, role if visible else "")


func _draw() -> void:
	var y := size.y - 6.0
	var upto := lerpf(FUSE_INSET, size.x - FUSE_INSET, _share)
	var tint := HudHeader.CIRCLE_DANGER_COLOR if _soon else HudKit.GOLD_COLOR
	draw_line(Vector2(FUSE_INSET, y), Vector2(size.x - FUSE_INSET, y), Color(0.0, 0.0, 0.0, 0.45), 3.0)
	draw_line(Vector2(FUSE_INSET, y), Vector2(upto, y), Color(tint, 0.9), 3.0)
	draw_circle(Vector2(upto, y), 3.4, tint.lightened(0.45))
