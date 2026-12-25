## 크게 보이는 유닛의 두 배 시트 (<이름>_hd.json · moves_hd_N.png). 큰 모니터(FHD · QHD)에서만 쓰고, 휴대폰과 OpenGL 로 도는 옛 기기는 작은 시트를 읽는다.
## 휴대폰 묶음에는 두 배 시트가 들어가지 않는다 (export_presets.cfg 의 exclude_filter).
extends RefCounted

const MARK := "_hd"


static func wanted() -> bool:
	return not OS.has_feature("mobile") and RenderingServer.get_current_rendering_method() != "gl_compatibility"


## 폴더에서 읽을 설명 파일
static func meta_path(folder: String, sprite: String) -> String:
	var sharp := folder + sprite + MARK + ".json"
	return sharp if wanted() and FileAccess.file_exists(sharp) else folder + sprite + ".json"


## 전투에 들어가기 전에 미리 읽을 그림들
static func pictures(folder: String, sprite: String) -> PackedStringArray:
	var found: PackedStringArray = []
	if meta_path(folder, sprite).get_basename().ends_with(MARK):
		while ResourceLoader.exists(folder + "moves%s_%d.png" % [MARK, found.size()]):
			found.append(folder + "moves%s_%d.png" % [MARK, found.size()])
	elif ResourceLoader.exists(folder + "moves.png"):
		found.append(folder + "moves.png")
	return found
