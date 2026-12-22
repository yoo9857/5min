## 장면 전환기가 화면을 소유한다. 각 게임은 목적지와 매개변수에 맞는 연출만 정한다.
extends Control

var load_ratio := 0.0
var mounted := false
var suspend_target := false
var mount_lead := 0.0


func begin(_from: String, _to: String, _params: Dictionary) -> float:
	return 0.0


func prepare(_scene: Node) -> Callable:
	return Callable()


func mount_step(_scene: Node) -> bool:
	return true


func finish() -> void:
	hide()
