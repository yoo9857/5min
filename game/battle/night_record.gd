## 긴 밤(무한 모드)의 기록 지키기. 끝이 없는 모드라 스스로 그만두는 것도, 아이폰이 뒤로 간 앱을 말없이 끝내는 것도 한 판의 끝이다:
## 일시정지에서 로비로 · 다시 하기로 나가면 그때까지를 결과로 보내고, 앱이 뒤로 가면 적어 두었다가 다시 켰을 때 보낸다 (HttpBackend.keep_draft)
extends Node

var _host: Battle
var _kept := false


func _init(host: Battle) -> void:
	_host = host


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _host.state != Battle.State.ENDED:
		_kept = true
		Backend.keep_draft(_host.tally())


## 돌아와 이어 하고 있다 (멈춘 동안에는 돌지 않는다)
func _process(_delta: float) -> void:
	if _kept:
		_kept = false
		Backend.drop_draft()


## 결과 창 없이 떠난다
func settle() -> void:
	if _host.state == Battle.State.PAUSED:
		Backend.report_battle(_host.stage_id, false, _host.tally(), func(_r: Dictionary) -> void: pass)
