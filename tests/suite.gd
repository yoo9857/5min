## 영역별 시험(tests/suites/*.gd)의 바탕. 이름이 test_ · prop_ 로 시작하는 함수는 실행기(test_runner.gd)가 스스로 찾아 부른다.
## 영역 파일은 서로 부르지 않는다. 둘 이상이 쓰는 도우미만 여기 둔다.
extends Node

const TEST_PROFILE := "user://test_profile.json"
const DeviceSettings := preload("res://game/app/device_settings.gd")
const TEST_SAVE := "user://test_save.json"


## 테스트가 기대하는 화면 글자의 언어. 기기 언어를 따르게 두면 한국어 기기에서는 통과하고 영어 기기(CI)에서는 화면 글자 비교가 실패했다.
## 세이브를 지우고 프로필을 새로 열면 언어 설정도 처음(기기 언어)으로 돌아가므로, 새로 연 뒤에는 다시 둔다
const TEST_LANGUAGE := "ko"


## 확인 하나의 결과를 받는 곳: func(통과했나: bool, 이름: String). 실행기가 넣어 준다
var report: Callable


func check(cond: bool, label: String) -> void:
	report.call(cond, label)


## 게임 시간으로 sec 초를 보낸다. 화면도 이 시간으로 움직이므로 PC 가 바쁘거나 고정 프레임(--fixed-fps)이어도 결과가 같다.
## 첫 프레임은 세지 않는다 (무거운 장면을 만든 직후의 긴 delta 로 바로 끝나 버린다).
## Time.get_ticks_msec() 로 기다리면 바쁜 PC 에서 연출이 덜 끝난 채 확인하게 된다 (lint test-suites)
func pass_time(sec: float) -> void:
	var left := sec
	await get_tree().process_frame
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()


## 앞 영역이 남긴 것 없이 시작한다: 세이브를 지우고 프로필을 새로 연다
func open_fresh_profile() -> void:
	_clear_save(TEST_PROFILE)
	Profile.unlock_all = true
	Profile.open(TEST_PROFILE)
	Profile.set_setting("language", TEST_LANGUAGE)


func _clear_save(path: String) -> void:
	for file: String in [path, DeviceSettings.path_for(path)]:
		for suffix: String in ["", SaveStore.BACKUP_SUFFIX, SaveStore.TEMP_SUFFIX, SaveStore.KEPT_SUFFIX]:
			if FileAccess.file_exists(file + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file + suffix))
