## iOS 내보내기에 홈 화면 이름을 언어마다 넣고 (ios/names/<언어>.lproj) 화면 박자와 로그인 창의 코드를 끼운다 (NATIVE). 이 폴더의 언어가 App Store 에 「지원 언어」로도 보인다.
## Godot 은 프로젝트의 번역 파일 목록에 있는 언어만 만들어 주는데, 이 게임은 번역을 실행 중에 texts.json 에서 읽어 그 목록이 비어 있다.
## 폴더에 없는 언어는 project.godot 의 config/name.ios 로 보인다.
@tool
extends EditorExportPlugin

const NAMES := "res://addons/five_sign_in/ios/names/"
## 엔진이 열어 두지 않은 두 가지: 화면 신호를 원하는 프레임으로 (game/app/frame_rate.gd) · 게임 위에 뜨는 로그인 창 (game/net/web_window.gd)
const NATIVE := "res://addons/five_sign_in/ios/native.cpp.txt"


func _get_name() -> String:
	return "FiveAppleExport"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformIOS


func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	if not features.has("ios"):
		return
	for folder: String in DirAccess.get_directories_at(NAMES):
		add_apple_embedded_platform_bundle_file(NAMES + folder)
	add_apple_embedded_platform_framework("AuthenticationServices.framework")
	add_apple_embedded_platform_cpp_code(FileAccess.get_file_as_string(NATIVE))
