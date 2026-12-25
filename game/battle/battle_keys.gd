## 전투의 단축키 (PC 키보드 · 게임패드). 화면의 단추를 누른 것과 같은 길을 탄다 (HudBuildBar) → 규칙이 갈라지지 않는다.
##   키보드: 1~5 타워 칸 (한 번 고르고 한 번 더 짓기) · Tab 일반 / 특별 바꾸기 · Esc 일시정지 ↔ 계속
##   패드:   왼쪽 스틱 이동 · LB / RB 지을 수 있는 타워 고르기 · A 고르기 / 짓기 · X 일반 / 특별 · Y 전투 정보 · START 일시정지. 창이 열리면 커서로 (Pad)
## Esc 로 멈추는 것은 Battle 이, 푸는 것은 여기가 한다: 멈춘 동안 전투 노드는 키를 받지 못한다.
extends Node

const DIGITS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
## 이번 실행에서 패드 조작을 한 번 알려 줬나
static var told := false

var _battle: Battle


func _init(battle: Battle) -> void:
	_battle = battle


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Pad.drive = func() -> bool: return is_instance_valid(_battle) and _battle.state == Battle.State.RUNNING and not _battle._hud.is_modal_open()
	Pad.pressed.connect(_on_pad)


func _exit_tree() -> void:
	Pad.drive = Callable()


func _process(_delta: float) -> void:
	if Pad.active and not told and Pad.driving():
		told = true
		_battle._hud.tell(T.t("pad.help"))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if _battle.state == Battle.State.PAUSED and event.is_action_pressed("ui_cancel"):
		_battle.resume()
		get_viewport().set_input_as_handled()
		return
	if _battle.state != Battle.State.RUNNING:
		return
	var at := DIGITS.find(key.physical_keycode)
	if at >= 0:
		_battle._hud.press_tower(at)
	elif key.physical_keycode == KEY_TAB:
		_battle._hud.build_bar.swap_deck()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_pad(button: JoyButton) -> void:
	var hud := _battle._hud
	match button:
		JOY_BUTTON_LEFT_SHOULDER:
			hud.build_bar.cycle(-1)
		JOY_BUTTON_RIGHT_SHOULDER:
			hud.build_bar.cycle(1)
		JOY_BUTTON_A:
			hud.build_bar.confirm()
		JOY_BUTTON_B:
			hud.build_bar.select("")
		JOY_BUTTON_X:
			hud.build_bar.swap_deck()
		JOY_BUTTON_Y:
			hud.details_requested.emit()
		JOY_BUTTON_START:
			_battle.pause()
