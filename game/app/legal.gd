## 약관 · 정책 (balance legal, 웹사이트 web/landing): 처음 동의 창(ConsentSheet) · 설정 창 · 상점이 같이 쓴다.
## 링크는 웹사이트(legal.site + 경로)를 기기 브라우저로 연다. 동의는 기기 설정에 약관 버전으로 남긴다 → 버전을 올리면 동의 창이 다시 뜬다.
class_name Legal
extends RefCounted

## 링크 순서 = 설정 창의 단추 순서. 값 = 웹사이트 경로
const PAGES := { "terms": "/terms/", "privacy": "/privacy/", "refund": "/refund/", "support": "/support/" }
const COLUMNS := 2


static func url(page: String) -> String:
	return str(GameDB.bal("legal.site", "")).trim_suffix("/") + str(PAGES.get(page, "/"))


static func open(page: String) -> void:
	var err := OS.shell_open(url(page))
	if err != OK:
		GameLog.warn("Legal", "링크를 열지 못함: %s (%s)" % [url(page), error_string(err)])


static func version() -> String:
	return str(GameDB.bal("legal.terms_version", ""))


## 지금 약관 버전에 동의했나
static func agreed() -> bool:
	return str(Profile.setting("terms_agreed")) == version()


## 실제로 노는 실행인가: 출시 빌드 · 폰에서 도는 빌드 (디버그여도 출시판과 같게) · dev_run. 테스트 · 증거 도구에서는 동의 창이 저절로 뜨지 않는다
static func live() -> bool:
	return not OS.is_debug_build() or OS.has_feature("mobile") or DevReload.enabled


## 동의를 기다리는 중 — 이동안 서버에 새 계정을 만들지 않는다 (HttpBackend._login_then)
static func pending() -> bool:
	return live() and not agreed()


static func agree() -> void:
	Profile.set_setting("terms_agreed", version())


## 설정 창 맨 아래 사업자 표시 두 줄 (전자상거래법 표시 항목 중 짧은 것, 나머지는 웹사이트 맨 아래). 번호가 줄 중간에서 끊기지 않게 줄을 나눠 둔다
static func business_line() -> String:
	var first := T.t("legal.business", [GameDB.bal("legal.business_name", ""), GameDB.bal("legal.business_reg", "")])
	return first + "\n" + T.t("legal.mail_order", [GameDB.bal("legal.mail_order", "")])


## 링크 단추 묶음 (pages 순서대로, COLUMNS 칸씩)
static func links(pages: Array, height: float) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = mini(COLUMNS, pages.size())
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	for page: String in pages:
		var button := UiTheme.button(T.t("legal." + page), height)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
		button.pressed.connect(open.bind(page))
		grid.add_child(button)
	return grid
