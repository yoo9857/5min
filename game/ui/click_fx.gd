## 눌림 연출 (화면 맨 위에 겹쳐 둔다): 그 화면의 모든 단추에 저절로 붙는다.
## 누르는 순간 단추가 살짝 눌리고(작아짐), 떼면 튀어 오르며 제자리로 — 그리고 누른 자리에서 탭 이펙트 스프라이트가 터진다.
## 단추는 host 아래에 생기는 대로 찾아 잇는다 (나중에 만들어지는 칸 · 상세 판의 단추도). 메타 "no_click_fx" 가 있는 단추는 건너뛴다.
## 크기를 스스로 움직이는 단추(전투의 타워 설치 칸: 고르면 커진다)는 메타 KEEP_SCALE 을 단다 → 이펙트만 터지고 크기는 건드리지 않는다.
## 스프라이트: art/ui/icons/tap_spin/ (tools/art/gen_spin.py, kind burst). 없으면 고리가 퍼지는 도형으로 대신. 수치는 balance.json click_fx.
class_name ClickFx
extends Control

const FRAME_DIR := "res://art/ui/icons/tap_spin/"
const META := "spin.json"
const RING := Color(1.0, 0.86, 0.4)
const Slices := preload("res://core/slices.gd")
## 로딩 화면이 도는 동안 한 번에 잇는 칸 수 (로비는 2천 칸이라 한 번에 하면 멈칫한다)
const BATCH := 250
const KEEP_SCALE := "click_fx_keep_scale"
const SOUND := "click_fx_sound"

var host: Node
## 누르면 소리도 낸다 (로비). 전투의 단추는 제 소리를 스스로 낸다
var voiced := false
var _frames: Array[Texture2D] = []
var _fps := 24.0
var _bursts: Array[Dictionary] = []
var _cfg: Dictionary = {}
var _tweens: Dictionary = {}


## host = 이 아래의 단추들에 붙는다 (보통 화면 루트)
static func attach(to: Control, with_sound := false) -> ClickFx:
	var fx := ClickFx.new()
	fx.voiced = with_sound
	fx.host = to
	to.add_child(fx)
	return fx


## 이 단추를 누르면 나는 소리 (효과음 목록의 이름, "" = 조용히: 누른 결과가 제 소리를 낸다). 적지 않으면 "click"
static func sounds(button: BaseButton, sound: String) -> void:
	button.set_meta(SOUND, sound)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = int(GameDB.bal("click_fx.z", 200))
	_cfg = GameDB.bal("click_fx", {})
	_load_frames()
	get_tree().node_added.connect(_on_node_added)
	var pieces: Array[Node] = [host]
	pieces.append_array(host.find_children("*", "Control", true, false) if host != null else [])
	var steps: Array[Callable] = []
	for from: int in range(0, pieces.size(), BATCH):
		steps.append(_hook_some.bind(pieces.slice(from, from + BATCH)))
	Slices.build(steps)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func frame_count() -> int:
	return _frames.size()


func live_bursts() -> int:
	return _bursts.size()


func _load_frames() -> void:
	if not FileAccess.file_exists(FRAME_DIR + META):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(FRAME_DIR + META))
	if not (meta is Dictionary):
		return
	_fps = maxf(1.0, float((meta as Dictionary).get("fps", 24)))
	for i: int in int((meta as Dictionary).get("frames", 0)):
		var path := "%sframe_%02d.png" % [FRAME_DIR, i]
		if ResourceLoader.exists(path):
			_frames.append(load(path) as Texture2D)


func _hook_some(pieces: Array) -> void:
	for piece: Variant in pieces:
		if is_instance_valid(piece):
			_hook(piece)


func _on_node_added(node: Node) -> void:
	if host != null and is_instance_valid(host) and host.is_ancestor_of(node):
		_hook(node)


## 밀어서 넘기는 목록 안의 단추 · 판은 손가락을 목록에도 넘긴다. 그러지 않으면 그 위에서 민 것이 목록에 닿지 않아 꼼짝하지 않는다 (밀기 시작하면 목록이 누름을 취소시킨다)
static func let_drag(piece: Control) -> void:
	if piece.mouse_filter != Control.MOUSE_FILTER_STOP or piece is Range or piece is LineEdit or piece is TextEdit:
		return
	var at := piece.get_parent_control()
	while at != null:
		if at is ScrollContainer:
			piece.mouse_filter = Control.MOUSE_FILTER_PASS
			return
		at = at.get_parent_control()


func _hook(node: Node) -> void:
	if node is Control:
		let_drag(node as Control)
	if not (node is BaseButton) or node.has_meta("click_fx") or node.has_meta("no_click_fx"):
		return
	var button: BaseButton = node
	button.set_meta("click_fx", true)
	button.button_down.connect(_on_down.bind(button))
	button.button_up.connect(_on_up.bind(button))
	if voiced:
		button.pressed.connect(_speak.bind(button))


## 뗄 때 난다: 목록을 끌어 미는 동안에는 단추가 눌린 것이 아니므로 조용하다
func _speak(button: BaseButton) -> void:
	var sound := str(button.get_meta(SOUND, "click"))
	if sound != "":
		Sfx.play(sound)


## 누름: 가운데를 축으로 살짝 작아지고, 누른 자리에서 이펙트가 터진다
func _on_down(button: BaseButton) -> void:
	if button.disabled or not is_instance_valid(button):
		return
	if not button.has_meta(KEEP_SCALE):
		button.pivot_offset = button.size * 0.5
		_tween(button).tween_property(button, "scale", Vector2.ONE * _n("press_scale"), _n("press_sec")).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	burst(get_local_mouse_position() if _inside(button) else get_global_transform().affine_inverse() * button.get_global_rect().get_center())


## 뗌: 조금 크게 튀었다가 제자리로
func _on_up(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.has_meta(KEEP_SCALE):
		return
	button.pivot_offset = button.size * 0.5
	var tw := _tween(button)
	tw.tween_property(button, "scale", Vector2.ONE * _n("pop_scale"), _n("pop_sec")).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(button, "scale", Vector2.ONE, _n("settle_sec")).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 마우스가 없는 아이폰에서는 자리를 묻지 않는다 (엔진 오류가 남는다)
func _inside(button: BaseButton) -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE) and button.get_global_rect().has_point(get_global_mouse_position())


## 단추마다 움직임은 하나만 (빠르게 여러 번 눌러도 겹쳐 떨리지 않게 앞의 것을 끊는다)
func _tween(button: BaseButton) -> Tween:
	var id := button.get_instance_id()
	var old: Variant = _tweens.get(id)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw := button.create_tween()
	_tweens[id] = tw
	return tw


## 그 자리(이 컨트롤 좌표)에서 탭 이펙트를 한 번 튼다
func burst(at: Vector2) -> void:
	if _bursts.size() >= int(_n("max_bursts")):
		_bursts.pop_front()
	_bursts.append({ "at": at, "t": 0.0 })
	queue_redraw()


func _process(delta: float) -> void:
	if _bursts.is_empty():
		return
	var length := burst_length()
	for item: Dictionary in _bursts:
		item["t"] = float(item["t"]) + delta
	_bursts = _bursts.filter(func(item: Dictionary) -> bool: return float(item["t"]) < length)
	queue_redraw()


## 이펙트 한 번의 길이 (초)
func burst_length() -> float:
	return _frames.size() / _fps if not _frames.is_empty() else _n("ring_sec")


func _draw() -> void:
	var side := _n("size")
	for item: Dictionary in _bursts:
		var at := Vector2(item["at"])
		var t := float(item["t"])
		if not _frames.is_empty():
			var index := mini(_frames.size() - 1, int(t * _fps))
			draw_texture_rect(_frames[index], Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)
			continue
		var k := clampf(t / maxf(0.001, _n("ring_sec")), 0.0, 1.0)
		draw_arc(at, side * 0.5 * k, 0.0, TAU, 32, Color(RING, 1.0 - k), 5.0 * (1.0 - k) + 1.0, true)
