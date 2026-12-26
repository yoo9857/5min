## 게임 밖의 공식 자리 두 곳: 홈페이지(legal.site)와 디스코드 초대(balance community.discord).
## 디스코드는 주소가 있을 때만 보인다. 주소는 데이터 패치로 켜고 끈다 → 표가 잘못되어도 엉뚱한 곳을 열지 않게 디스코드 초대 주소만 받는다 (docs/COMMUNITY.md)
class_name Community
extends RefCounted

const Opt := preload("res://game/ui/option_skin.gd")
const INVITE := "^https://(discord\\.gg|discord\\.com/invite)/[A-Za-z0-9-]{2,32}$"
## 홈페이지는 한국어가 뿌리, 나머지는 /en/ 처럼 언어 칸 (web/landing)
const HOME_LANGUAGE := "ko"


## 초대 주소. 비었거나 모양이 다르면 ""
static func invite() -> String:
	var url := str(GameDB.bal("community.discord", ""))
	return url if RegEx.create_from_string(INVITE).search(url) != null else ""


## 지금 언어의 홈페이지
static func site() -> String:
	var code := Profile.language()
	return str(GameDB.bal("legal.site", "")).trim_suffix("/") + ("/" if code == HOME_LANGUAGE else "/%s/" % code)


## 디스코드 단추. 아직 열지 않았으면 null
static func button(height: float, bright := false) -> Button:
	return null if invite() == "" else _link(T.t("community.discord"), height, bright, invite)


static func site_button(height: float, bright := false) -> Button:
	return _link(T.t("community.site"), height, bright, site)


static func _link(caption: String, height: float, bright: bool, where: Callable) -> Button:
	var go := Opt.action(caption, height, bright)
	go.pressed.connect(func() -> void:
		Sfx.play("click")
		visit(where))
	return go


## 그 주소를 연다 (where = invite · site)
static func visit(where: Callable) -> void:
	var err := OS.shell_open(str(where.call()))
	if err != OK:
		GameLog.warn("Community", "주소를 열지 못함: %s" % error_string(err))
