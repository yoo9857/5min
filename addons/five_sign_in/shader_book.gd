## 셰이더 미리 굽기 (프리셋의 shader_baker/enabled): 폰이 효과를 처음 그릴 때 셰이더를 컴파일하느라 0.5 ~ 2초 멈추던 것을 내보낼 때 끝낸다 (docs/PERFORMANCE.md).
## 엔진은 파일로 저장된 재질의 셰이더만 굽는데, 이 게임은 재질을 모두 코드로 만든다. 그래서 내보내는 동안만 빈 묶음(BOOK)에 모든 셰이더의 재질을 채워 보여 준다.
## 그리는 장치가 있어야 굽는다: --headless 로 내보내면 엔진이 말없이 건너뛴다 → tools/ios_run.sh 는 창을 띄워 내보내고 구운 수를 센다.
@tool
extends EditorExportPlugin

const BOOK := "res://game/battle/shader_book.tres"
const ROOTS: Array[String] = ["res://game", "res://core", "res://art"]
const GROUND := "res://game/battle/ground_mesh.gd"

var _baking := false


func _get_name() -> String:
	return "FiveShaderBook"


func _begin_customize_resources(_platform: EditorExportPlatform, features: PackedStringArray) -> bool:
	_baking = features.has("shader_baker")
	return _baking


## 셰이더 · 그리기 설정 · 최소 iOS 가 바뀌면 지난번에 구운 것을 다시 쓰지 않는다
func _get_customization_configuration_hash() -> int:
	var all := FileAccess.get_md5("res://project.godot") + str(get_export_preset().get("application/min_ios_version")) + FileAccess.get_md5((get_script() as Script).resource_path) if _baking else "off"
	for path: String in _shaders(["gdshader", "gdshaderinc", "gd"] if _baking else []):
		if path.get_extension() != "gd" or path == GROUND:
			all += path + FileAccess.get_md5(path)
	return all.hash()


func _customize_resource(resource: Resource, path: String) -> Resource:
	if path != BOOK:
		return null
	var materials: Array[Material] = []
	for each: String in _shaders(["gdshader"]):
		materials.append(_wear(load(each) as Shader))
	materials.append_array(_ground())
	materials.append_array(_plain())
	resource.set_meta(&"materials", materials)
	_forget("res://.godot/exported")
	print("셰이더 묶음: 재질 %d개를 굽는다" % materials.size())
	return resource


## 엔진은 전에 구운 것도 목록(file_cache)에서 다시 담는다 → 새로 구울 때는 비워, 이제 안 쓰는 것이 앱에 쌓이지 않게
static func _forget(folder: String) -> void:
	for sub: String in DirAccess.get_directories_at(folder):
		_forget(folder.path_join(sub))
	for file: String in DirAccess.get_files_at(folder):
		if file == "file_cache" and folder.contains("shader_baker"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))


static func _shaders(kinds: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var left: Array[String] = ROOTS.duplicate()
	while not left.is_empty():
		var folder: String = left.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			left.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() in kinds:
				out.append(folder.path_join(file))
	out.sort()
	return out


static func _wear(shader: Shader) -> ShaderMaterial:
	var worn := ShaderMaterial.new()
	worn.shader = shader
	return worn


## 바닥은 GroundMesh 가 앞에 #define 을 붙인 사본으로 그린다 (_variant 와 같은 순서). 붙는 줄의 모든 짝
static func _ground() -> Array[Material]:
	var out: Array[Material] = []
	var known := (load(GROUND) as Script).get_script_constant_map()
	var code := (load(known["SHADER_PATH"]) as Shader).code
	var first := code.find("\n") + 1
	for place: String in ["", "#define GROUND_PASS", "#define GROUND_COURT"]:
		for bits: int in 8:
			var lines := "" if place == "" else place + "\n"
			for i: int in 3:
				if bits & (1 << i):
					lines += str(known[["NO_HILLS", "NO_STAMPS", "LITE"][i]]) + "\n"
			var made := Shader.new()
			made.code = code.substr(0, first) + lines + code.substr(first)
			out.append(_wear(made))
	return out


## 셰이더 파일 없이 쓰는 엔진 재질: 더해 그리는 화면 빛 · 그림자와 파편 판 · 칼빛(HeroRig._additive) · 덩어리(Visuals.make_mesh) · Sprite3D 가 스스로 만드는 것
static func _plain() -> Array[Material]:
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var flash := _sheet(BaseMaterial3D.CULL_DISABLED)
	flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var shard := _sheet(BaseMaterial3D.CULL_BACK)
	shard.vertex_color_use_as_albedo = true
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var out: Array[Material] = [glow, _sheet(BaseMaterial3D.CULL_BACK), flash, shard, StandardMaterial3D.new(), glass]
	for billboard: BaseMaterial3D.BillboardMode in [BaseMaterial3D.BILLBOARD_DISABLED, BaseMaterial3D.BILLBOARD_ENABLED]:
		var sprite := _sheet(BaseMaterial3D.CULL_DISABLED)
		sprite.vertex_color_use_as_albedo = true
		sprite.vertex_color_is_srgb = true
		sprite.billboard_mode = billboard
		out.append(sprite)
	return out


static func _sheet(cull: BaseMaterial3D.CullMode) -> StandardMaterial3D:
	var sheet := StandardMaterial3D.new()
	sheet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sheet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet.cull_mode = cull
	return sheet
