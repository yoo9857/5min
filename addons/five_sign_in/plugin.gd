## 편집기 플러그인: Android 로 내보낼 때 네이티브 로그인 AAR 과 그 의존성을, iOS 로 내보낼 때 언어별 앱 이름을 넣고, 셰이더를 미리 굽는다 (게임 실행 중에는 쓰이지 않는다)
@tool
extends EditorPlugin

var _exports: Array[EditorExportPlugin] = []


func _enter_tree() -> void:
	_exports = [preload("res://addons/five_sign_in/export_plugin.gd").new(), preload("res://addons/five_sign_in/ios_export.gd").new(),
		preload("res://addons/five_sign_in/shader_book.gd").new()]
	for each: EditorExportPlugin in _exports:
		add_export_plugin(each)


func _exit_tree() -> void:
	for each: EditorExportPlugin in _exports:
		remove_export_plugin(each)
	_exports.clear()
