## 장면 경로를 한 곳에서. 장면 파일을 옮기면 여기만 고친다 (tests 가 파일 존재를 확인).
class_name Routes
extends RefCounted

const BOOT := "res://scenes/boot.tscn"
const LOBBY := "res://scenes/lobby.tscn"
const BATTLE := "res://scenes/battle.tscn"
const ALL: Array[String] = [BOOT, LOBBY, BATTLE]
