## 진짜 한글 입력기로 글칸을 쳐 보는 창. 글쇠는 tools/verify/ime_type.py 가 보낸다. 칸의 글 · 커서 · 조합 중인 글자를 바뀔 때마다 적고, 엔터를 받으면 친 글을 알리고 칸을 비운다
##   -- plain = 엔진의 칸 그대로, 기본 = 게임의 칸 (TypeLine)
extends Node

const TypeLine := preload("res://game/ui/type_line.gd")

var _edit: LineEdit
var _seen := ""


func _ready() -> void:
	_edit = LineEdit.new() if "plain" in OS.get_cmdline_user_args() else TypeLine.new()
	_edit.position = Vector2(60, 300)
	_edit.size = Vector2(560, 70)
	_edit.gui_input.connect(func(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key != null and (key.pressed or key.unicode > 0):
			printerr("IME   key %d %s [%s]" % [key.keycode, "down" if key.pressed else "up", char(key.unicode) if key.unicode >= 32 else ""]))
	_edit.text_submitted.connect(func(_t: String) -> void:
		_edit.release_focus()
		printerr("IME done [%s]" % _edit.text)
		_edit.text = ""
		_edit.grab_focus.call_deferred())
	add_child(_edit)
	await get_tree().create_timer(0.5).timeout
	_edit.grab_focus()
	printerr("IME ready %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_IME_UPDATE:
		printerr("IME   note [%s]" % DisplayServer.ime_get_text())


func _process(_delta: float) -> void:
	var now := "text [%s] caret %d ime [%s]" % [_edit.text, _edit.caret_column, DisplayServer.ime_get_text()]
	if now != _seen:
		_seen = now
		printerr("IME %s" % now)
