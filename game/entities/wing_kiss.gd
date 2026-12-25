## 날개의 빛이 용사의 몸 · 머리에 닿은 모습: 그림 한 겹 위에 같은 그림을 겹쳐 빛만 더한다. 날개가 따로 붙인 것처럼 보이지 않게 한다
class_name WingKiss
extends RefCounted

const POWER := 0.9
## 공격하는 순간 더 밝아지는 만큼
const FLASH := 0.9

var _host: Node
var _skin: Node
var _mat := ShaderMaterial.new()
var _px := 1.0
var _shown: Texture2D
var _flipped := false


## 날개 id 의 두 빛 [몸통, 심지]
static func hues(id: String) -> Array[Color]:
	return [Color.from_string(str(GameDB.wings[id]["tone"]), Color.WHITE), Color.from_string(str(GameDB.wings[id]["core"]), Color.WHITE)]


## host 위에 skin (Sprite3D · Sprite2D) 을 얹는다: 자식이라 자리 · 기울기 · 보이기를 그대로 따른다. px = 그림 1 px 의 길이
func _init(host: Node, skin: Node, tone: Color, hot: Color, shader: Shader, px: float) -> void:
	_host = host
	_skin = skin
	_px = px
	_mat.shader = shader
	_mat.set_shader_parameter("glow", tone)
	_mat.set_shader_parameter("hot", hot)
	skin.set("material_override" if skin is Sprite3D else "material", _mat)
	host.add_child(skin)


## lamps = 날개뼈 두 곳 (host 안의 자리), tall = 용사의 키 (같은 단위), dir = 보는 쪽 (아래가 +y)
func shine(lamps: Array[Vector2], tall: float, dir: Vector2, flare: float, strength: float) -> void:
	var tex := _picture()
	var flip := bool(_host.get("flip_h"))
	_skin.set("visible", tex != null)
	if tex == null:
		return
	if tex != _shown or flip != _flipped:
		_shown = tex
		_flipped = flip
		_put(tex, flip)
	_mat.set_shader_parameter("lamp", PackedVector2Array(lamps))
	_mat.set_shader_parameter("tall", tall)
	_mat.set_shader_parameter("ahead", dir.x)
	_mat.set_shader_parameter("rear", smoothstep(0.1, -0.5, dir.y))
	_mat.set_shader_parameter("power", strength * POWER * (1.0 + FLASH * flare * Calm.light()))


func _put(tex: Texture2D, flip: bool) -> void:
	var cut := SpriteVisual.cut_of(tex)
	var sheet: Texture2D = cut["sheet"]
	var up := -1.0 if _skin is Sprite3D else 1.0
	_skin.set("texture", tex)
	_skin.set("flip_h", flip)
	for key: String in ["offset", "centered"]:
		_skin.set(key, _host.get(key))
	if _skin is Sprite3D:
		_px = float(_host.get("pixel_size"))
		_skin.set("pixel_size", _px)
		_mat.set_shader_parameter("sheet", sheet)
	_mat.set_shader_parameter("cell", cut["cell"])
	_mat.set_shader_parameter("per", Vector2(-1.0 if flip else 1.0, up) / (sheet.get_size() * _px))


func _picture() -> Texture2D:
	var frames: SpriteFrames = _host.get("sprite_frames") if _host is AnimatedSprite3D or _host is AnimatedSprite2D else null
	if frames == null:
		return _host.get("texture") if _host is Sprite3D or _host is Sprite2D else null
	return frames.get_frame_texture(_host.get("animation"), int(_host.get("frame")))
