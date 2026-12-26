## 전투 머리줄의 가는 체력 막대 (unit_bar.gd): 값 · 뒤따르는 띠의 규칙은 GaugeBar 그대로이고 그리는 것만 다르다 (life_bar.gdshader).
extends GaugeBar

## 방금 맞았다
signal struck

const SHADER := preload("res://game/ui/hud/life_bar.gdshader")
## 맞은 순간의 번쩍임이 가라앉는 빠르기
const FLASH_FADE := 4.0

var _look := ShaderMaterial.new()
var _flash := 0.0
var _last := 0.0


func _init(tone: Color, foe := false) -> void:
	color = tone
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = SHADER
	_look.set_shader_parameter("mirrored", foe)
	material = _look


## 여러 겹 가운데 지금 깎이는 겹 (남은 비율의 구간)
func wake(from: float, upto: float) -> void:
	_look.set_shader_parameter("awake", Vector2(from, upto))


## 맞은 것이 아니라 시간이 흐른 것: 번쩍임 · 뒤따르는 띠 없이 그 자리로
func settle(v: float) -> void:
	if absf(v - value) * size.x < 0.5 * max_value:
		return
	value = v
	_trail = value
	_last = value


func _process(delta: float) -> void:
	super(delta)
	if value < _last - max_value * 0.002:
		_flash = 1.0
		struck.emit()
	_last = value
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * FLASH_FADE)
		_look.set_shader_parameter("flash", _flash * Calm.light())


func _draw() -> void:
	_look.set_shader_parameter("box", size)
	_look.set_shader_parameter("share", value / max_value)
	_look.set_shader_parameter("trail", _trail / max_value)
	_look.set_shader_parameter("tint", color)
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
