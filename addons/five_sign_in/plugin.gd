## 편집기 플러그인: Android 로 내보낼 때 네이티브 로그인 AAR 과 그 의존성을 넣는다 (게임 실행 중에는 쓰이지 않는다)
@tool
extends EditorPlugin

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = preload("res://addons/five_sign_in/export_plugin.gd").new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null
