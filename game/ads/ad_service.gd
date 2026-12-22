## 보상형 광고 자리 (docs/ADS.md). 화면은 AdService.show_rewarded(host, placement, done) 만 부르고 결과 하나를 받는다:
##   COMPLETED = 끝까지 봤다 (이때만 보상) · SKIPPED = 중간에 닫았다 · FAILED = 불러오지 못했다 · UNAVAILABLE = 광고가 없다.
## 공급자: 실제 광고 SDK 플러그인을 붙이면 그것 (아직 없음 — docs/ADS.md "실제 SDK 붙이기"). 없으면 개발 빌드(디버그)에서만 가짜 광고(FakeAd).
## 출시 빌드에 SDK 가 없으면 UNAVAILABLE → 결과 화면은 광고 단추를 띄우지 않는다 (가짜 광고를 진짜처럼 내보내지 않게).
class_name AdService
extends RefCounted

const COMPLETED := "completed"
const SKIPPED := "skipped"
const FAILED := "failed"
const UNAVAILABLE := "unavailable"
const PROVIDER_FAKE := "fake"
const PROVIDER_NONE := "none"
## 광고 자리 이름 (실제 SDK 의 광고 단위를 고를 때 · 기록)
const PLACEMENT_RESULT := "result_bonus"

const FakeAd := preload("res://game/ads/fake_ad.gd")

## 테스트 · 증거 도구: 비어 있지 않으면 광고를 띄우지 않고 바로 이 결과를 준다
static var forced_outcome := ""
## 테스트 · 증거 도구: 공급자 고르기를 덮는다 ("" = 저절로)
static var forced_provider := ""
static var _showing := false


static func provider() -> String:
	if forced_provider != "":
		return forced_provider
	return PROVIDER_FAKE if OS.is_debug_build() else PROVIDER_NONE


static func available() -> bool:
	return provider() != PROVIDER_NONE


## 광고가 떠 있다 (그동안 결과 화면의 단추를 막는다)
static func showing() -> bool:
	return _showing


## 광고 하나를 띄우고 결과를 done.call(결과) 로 꼭 한 번 알린다. host = 가짜 광고를 올릴 노드 (그 장면 맨 위에 덮는다)
static func show_rewarded(host: Node, placement: String, done: Callable) -> void:
	if _showing:
		done.call(FAILED)
		return
	if not available():
		done.call(UNAVAILABLE)
		return
	if forced_outcome != "":
		done.call(forced_outcome)
		return
	if host == null or not host.is_inside_tree():
		done.call(FAILED)
		return
	GameLog.info("Ads", "보상형 광고 (%s, %s)" % [provider(), placement])
	_showing = true
	var ad := FakeAd.new()
	ad.finished.connect(func(watched: bool) -> void:
		var outcome := COMPLETED if watched else SKIPPED
		_showing = false
		GameLog.info("Ads", "광고 결과 %s" % outcome)
		if done.is_valid():
			done.call(outcome), CONNECT_ONE_SHOT)
	host.add_child(ad)
