## iOS 내보내기에 홈 화면 이름을 언어마다 넣는다 (ios/names/<언어>.lproj). 이 폴더의 언어가 App Store 에 「지원 언어」로도 보인다.
## Godot 은 프로젝트의 번역 파일 목록에 있는 언어만 만들어 주는데, 이 게임은 번역을 실행 중에 texts.json 에서 읽어 그 목록이 비어 있다.
## 폴더에 없는 언어는 project.godot 의 config/name.ios 로 보인다.
@tool
extends EditorExportPlugin

const NAMES := "res://addons/five_sign_in/ios/names/"


func _get_name() -> String:
	return "FiveAppleExport"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformIOS


func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	if not features.has("ios"):
		return
	for folder: String in DirAccess.get_directories_at(NAMES):
		add_apple_embedded_platform_bundle_file(NAMES + folder)
