## 가로 화면: 전투 탭의 큰 지도와 이야기 카드 (언어 4개 × 스테이지 전부)
extends "res://tests/suite.gd"


const Wide := preload("res://tests/wide_page_checks.gd")


func test_wide_story() -> void:
	await Wide.new().run(check, self, ["_stories"])
