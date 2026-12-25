## 웹사이트 확률 정보 페이지를 게임의 뽑기 규칙(Gacha.rates)으로 만든다 → 게임 안 [확률 보기]와 같은 값.
##   /rates/ (한국어 + 영어, PATH) · /ja/rates/ · /zh/rates/ (그 언어만, LOCALE_PAGES). 번체 /zh-hant/rates/ 는 tools/web_hant.py 가 간체에서 바꾼다.
## 「게임산업진흥에 관한 법률」: 확률형 아이템의 확률은 게임 안과 홈페이지에 공개한다 (일본 · 대만 · 홍콩도 그 나라 글로). 뽑기 표 · 시즌 · 천장을 고치면 다시 만든다:
##   <godot> --headless --path . res://tools/web_rates.tscn   그다음  python tools/web_hant.py
## tests/suites/account.gd (test_legal) 가 지금 파일들이 html() · page() 와 같은지 본다 — 다시 안 만들면 테스트가 실패한다.
class_name WebRates
extends Node

const PATH := "res://web/landing/rates/index.html"
const LOCALE_PAGES := { "ja": "res://web/landing/ja/rates/index.html", "zh": "res://web/landing/zh/rates/index.html" }
## 어느 시즌에도 들지 않는 날 (시즌이 없을 때의 표)
const NO_SEASON := "2000-01-01"
const CURRENCY := { "gems": ["보석", "gems"], "coins": ["코인", "coins"] }
const SITE := "https://5defense.com"
## 확률 페이지들의 언어 짝 (검색): 한국어 · 영어는 /rates/ 한 장에 같이 있다
const ALTERNATES := [["ko", "/rates/"], ["en", "/rates/"], ["ja", "/ja/rates/"], ["zh-Hans", "/zh/rates/"], ["zh-Hant", "/zh-hant/rates/"]]
## 위쪽 언어 바로가기
const LANG_LINKS := [["ko", "/rates/", "한국어 · English", ""], ["ja", "/ja/rates/", "日本語", "ja"], ["zh", "/zh/rates/", "简体中文", "zh-Hans"], ["zh-hant", "/zh-hant/rates/", "繁體中文", "zh-Hant"]]
## 한 언어짜리 페이지의 고정 글 (물건 · 묶음 · 등급 · 시즌 이름은 게임 글자표 texts.csv 에서)
const WORDS := {
	"ja": {
		"html_lang": "ja", "font": "M+PLUS+Rounded+1c:wght@500;800", "og": "/img/og-ja.jpg",
		"title": "確率情報（提供割合）— 5分だけ耐えろ！",
		"desc": "「5分だけ耐えろ！」のガチャ（確率型アイテム）の提供割合。ゲーム内ショップの［確率を見る］と同じ値です。",
		"h1": "確率情報（提供割合）",
		"lead": "ゲーム「5分だけ耐えろ！」のガチャ（確率型アイテム）の提供割合をすべて公開しています。ゲーム内ショップの［確率を見る］と同じ値です。",
		"rules": "ガチャのルール",
		"rule": "<strong>%s</strong>：1回 %s %s・%d回 %s %s。<b>%s</b> は遅くとも %d 回以内に必ず出ます。",
		"free": "種類ごとに1日1回、無料で引けます。",
		"season_rule": "シーズン中は、種類ごとにピックアップアイテム1つの確率が上がります（★）。下のシーズン表がその期間の実際の確率です。",
		"round": "確率は小数第3位を四捨五入して表示しています。",
		"base": "シーズンがないとき", "seasons": "シーズン", "th": ["アイテム", "レアリティ", "確率"], "gems": "ジェム", "coins": "コイン",
		"home": "/ja/",
		"foot": [["/ja/", "トップ"], ["/support/?lang=ja", "サポート"], ["/terms/#ja", "利用規約"], ["/refund/#ja", "返金ポリシー"], ["/privacy/#ja", "プライバシーポリシー"], ["/ja/rates/", "確率情報"], ["/ja/tokushoho/", "特定商取引法に基づく表記"]],
	},
	"zh": {
		"html_lang": "zh-Hans", "font": "ZCOOL+KuaiLe", "og": "/img/og-zh.jpg",
		"title": "概率公示 — 坚持5分钟！",
		"desc": "《坚持5分钟！》抽卡（随机道具）的概率公示，与游戏内商店【查看概率】中的数值相同。",
		"h1": "概率公示",
		"lead": "公示游戏《坚持5分钟！》中所有抽卡（随机道具）的概率，与游戏内商店【查看概率】中的数值相同。",
		"rules": "抽卡规则",
		"rule": "<strong>%s</strong>：单抽 %s %s · %d连抽 %s %s。<b>%s</b>品质最迟在%d次内必出。",
		"free": "每种每天可免费抽取1次。",
		"season_rule": "赛季期间，每种卡池中一个UP物品的概率会提高（★）。下方赛季表为该期间的实际概率。",
		"round": "概率保留两位小数（四舍五入）。",
		"base": "无赛季时", "seasons": "赛季", "th": ["物品", "品质", "概率"], "gems": "宝石", "coins": "金币",
		"home": "/zh/",
		"foot": [["/zh/", "首页"], ["/support/?lang=zh", "客服"], ["/terms/#zh", "服务条款"], ["/refund/#zh", "退款政策"], ["/privacy/#zh", "隐私政策"], ["/zh/rates/", "概率公示"]],
	},
}


func _ready() -> void:
	_write(PATH, html())
	for locale: String in LOCALE_PAGES:
		_write(str(LOCALE_PAGES[locale]), page(locale))
	get_tree().quit(0)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("rates: ", ProjectSettings.globalize_path(path))


## 페이지 전체 (한국어 + 영어 이름). 오늘 날짜 · 기기 언어와 상관없이 늘 같은 결과
static func html() -> String:
	var saved_date := Gacha.date_override
	var saved_locale := TranslationServer.get_locale()
	var ko := _names("ko")
	var en := _names("en")
	var out := PackedStringArray()
	out.append(_head())
	out.append("\t\t\t<h2>뽑기 규칙 · Rules</h2>\n\t\t\t<ul>\n")
	Gacha.date_override = NO_SEASON
	for pool: String in Gacha.POOLS:
		var cfg := Gacha.config(pool)
		var cur: Array = CURRENCY.get(str(cfg.get("currency", "gems")), ["", ""])
		var top := Gacha.top_rarity(pool)
		out.append("\t\t\t\t<li><strong>%s (%s)</strong>: 1회 %s %s · %d회 %s %s. <b>%s</b> 등급은 늦어도 %d회 안에 반드시 나옵니다. <span lang=\"en\">One pull %s %s, %d pulls %s %s. Guaranteed %s item within %d pulls.</span></li>\n" % [
			ko["pool." + pool], en["pool." + pool], _num(int(cfg.get("one", 0))), cur[0], Gacha.ten_count(), _num(int(cfg.get("ten", 0))), cur[0],
			ko["rarity." + top], Gacha.pity_limit(pool),
			_num(int(cfg.get("one", 0))), cur[1], Gacha.ten_count(), _num(int(cfg.get("ten", 0))), cur[1], en["rarity." + top], Gacha.pity_limit(pool)])
	if bool(GameDB.bal("gacha.free_daily", false)):
		out.append("\t\t\t\t<li>종류마다 하루 한 번 무료로 뽑을 수 있습니다. <span lang=\"en\">One free pull per banner every day.</span></li>\n")
	out.append("\t\t\t\t<li>시즌 동안에는 종류마다 픽업 물건 하나의 확률이 오릅니다(★). 아래 시즌 표가 그 기간의 실제 확률입니다. <span lang=\"en\">During a season, one pick-up item per banner (★) has a higher rate; each season table below shows the actual rates for those dates.</span></li>\n")
	out.append("\t\t\t\t<li>확률은 소수점 셋째 자리에서 반올림해 표시합니다. <span lang=\"en\">Rates are rounded to two decimal places.</span></li>\n")
	out.append("\t\t\t</ul>\n")
	out.append("\n\t\t\t<h2>시즌이 없을 때 · Base rates</h2>\n")
	out.append(_tables(ko, en, "\t\t\t"))
	out.append("\n\t\t\t<h2>시즌 · Seasons</h2>\n")
	for season: Dictionary in GameDB.gacha_seasons:
		Gacha.date_override = str(season["start"])
		TranslationServer.set_locale("ko")
		var name_ko := Gacha.season_name(season)
		TranslationServer.set_locale("en")
		var name_en := Gacha.season_name(season)
		out.append("\t\t\t<details>\n\t\t\t\t<summary><strong>%s</strong> (%s) · %s ~ %s</summary>\n" % [_esc(name_ko), _esc(name_en), season["start"], season["end"]])
		out.append(_tables(ko, en, "\t\t\t\t"))
		out.append("\t\t\t</details>\n")
	out.append(_foot())
	Gacha.date_override = saved_date
	TranslationServer.set_locale(saved_locale)
	return "".join(out)


## 한 언어짜리 페이지 (일본어 · 중국어): 일본 · 중화권 이용자가 그 나라 글로 확률을 볼 수 있게
static func page(locale: String) -> String:
	var w: Dictionary = WORDS[locale]
	var saved_date := Gacha.date_override
	var saved_locale := TranslationServer.get_locale()
	var names := _names(locale)
	var out := PackedStringArray()
	out.append(_head_one(locale))
	out.append("\t\t\t<h2>%s</h2>\n\t\t\t<ul>\n" % w["rules"])
	Gacha.date_override = NO_SEASON
	for pool: String in Gacha.POOLS:
		var cfg := Gacha.config(pool)
		var cur := str(w["coins"]) if str(cfg.get("currency", "gems")) == "coins" else str(w["gems"])
		var top := Gacha.top_rarity(pool)
		out.append("\t\t\t\t<li>" + str(w["rule"]) % [names["pool." + pool], _num(int(cfg.get("one", 0))), cur, Gacha.ten_count(), _num(int(cfg.get("ten", 0))), cur,
			names["rarity." + top], Gacha.pity_limit(pool)] + "</li>\n")
	if bool(GameDB.bal("gacha.free_daily", false)):
		out.append("\t\t\t\t<li>%s</li>\n" % w["free"])
	out.append("\t\t\t\t<li>%s</li>\n\t\t\t\t<li>%s</li>\n\t\t\t</ul>\n" % [w["season_rule"], w["round"]])
	out.append("\n\t\t\t<h2>%s</h2>\n" % w["base"])
	out.append(_tables_one(names, w, "\t\t\t"))
	out.append("\n\t\t\t<h2>%s</h2>\n" % w["seasons"])
	for season: Dictionary in GameDB.gacha_seasons:
		Gacha.date_override = str(season["start"])
		TranslationServer.set_locale(locale)
		out.append("\t\t\t<details>\n\t\t\t\t<summary><strong>%s</strong> · %s ~ %s</summary>\n" % [_esc(Gacha.season_name(season)), season["start"], season["end"]])
		out.append(_tables_one(names, w, "\t\t\t\t"))
		out.append("\t\t\t</details>\n")
	out.append(_foot_one(locale))
	Gacha.date_override = saved_date
	TranslationServer.set_locale(saved_locale)
	return "".join(out)


## 묶음마다 표 하나 (지금 Gacha.date_override 의 시즌 기준)
static func _tables(ko: Dictionary, en: Dictionary, indent: String) -> String:
	var out := PackedStringArray()
	for pool: String in Gacha.POOLS:
		out.append("%s<h3>%s · %s</h3>\n%s<table>\n%s\t<tr><th>물건 · Item</th><th>등급 · Rarity</th><th>확률 · Rate</th></tr>\n" % [indent, ko["pool." + pool], en["pool." + pool], indent, indent])
		for row: Dictionary in Gacha.rates(pool):
			var item := str(row["item"])
			var key := pool + ":" + item
			var star := "★ " if bool(row["pickup"]) else ""
			out.append("%s\t<tr><td>%s%s <small lang=\"en\">%s</small></td><td>%s · %s</td><td>%s</td></tr>\n" % [
				indent, star, _esc(str(ko[key])), _esc(str(en[key])), ko["rarity." + str(row["rarity"])], en["rarity." + str(row["rarity"])], Gacha.percent_text(float(row["percent"]))])
		out.append("%s</table>\n" % indent)
	return "".join(out)


static func _tables_one(names: Dictionary, w: Dictionary, indent: String) -> String:
	var out := PackedStringArray()
	var th: Array = w["th"]
	for pool: String in Gacha.POOLS:
		out.append("%s<h3>%s</h3>\n%s<table>\n%s\t<tr><th>%s</th><th>%s</th><th>%s</th></tr>\n" % [indent, names["pool." + pool], indent, indent, th[0], th[1], th[2]])
		for row: Dictionary in Gacha.rates(pool):
			var star := "★ " if bool(row["pickup"]) else ""
			out.append("%s\t<tr><td>%s%s</td><td>%s</td><td>%s</td></tr>\n" % [
				indent, star, _esc(str(names[pool + ":" + str(row["item"])])), names["rarity." + str(row["rarity"])], Gacha.percent_text(float(row["percent"]))])
		out.append("%s</table>\n" % indent)
	return "".join(out)


## 그 언어의 이름표: 묶음 · 등급 · 물건 ("pool:item")
static func _names(locale: String) -> Dictionary:
	TranslationServer.set_locale(locale)
	var out := {}
	for pool: String in Gacha.POOLS:
		out["pool." + pool] = T.t("gacha.pool." + pool)
		for row: Dictionary in GameDB.gacha:
			if str(row["pool"]) == pool:
				out[pool + ":" + str(row["item"])] = Gacha.item_name(pool, str(row["item"]))
	for rarity: String in Gacha.RARITY_RANK:
		out["rarity." + rarity] = T.t("tower.rarity." + rarity)
	return out


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


static func _esc(text: String) -> String:
	return text.xml_escape()


## 머리 공통: 아이콘 · 언어 짝 (검색)
static func _icons_and_alternates() -> String:
	var out := """<link rel="icon" href="/favicon.ico" sizes="16x16 32x32 48x48">
<link rel="icon" href="/img/favicon-96.png" type="image/png" sizes="96x96">
<link rel="apple-touch-icon" href="/img/icon-180.png">
"""
	for pair: Array in ALTERNATES:
		out += "<link rel=\"alternate\" hreflang=\"%s\" href=\"%s%s\">\n" % [pair[0], SITE, pair[1]]
	return out


## 위쪽 언어 바로가기 (current = 지금 페이지)
static func _lang_nav(current: String) -> String:
	var out := "\t\t<nav class=\"langs\" aria-label=\"Language\">\n"
	for link: Array in LANG_LINKS:
		var attr := (" lang=\"%s\"" % link[3]) if str(link[3]) != "" else ""
		var cur := " aria-current=\"true\"" if str(link[0]) == current else ""
		out += "\t\t\t<a href=\"%s\"%s%s>%s</a>\n" % [link[1], attr, cur, link[2]]
	return out + "\t\t</nav>\n"


static func _head() -> String:
	return """<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>확률 정보 · Drop Rates — 5defense</title>
<meta name="description" content="5분만 버텨! (Hold Out 5 Minutes!) 뽑기 확률 정보 · Drop rates">
<meta name="theme-color" content="#120f29">
<link rel="canonical" href="https://5defense.com/rates/">
<meta property="og:type" content="website">
<meta property="og:site_name" content="5defense">
<meta property="og:title" content="확률 정보 · Drop Rates — 5defense">
<meta property="og:url" content="https://5defense.com/rates/">
<meta property="og:image" content="https://5defense.com/img/og.jpg">
<meta name="twitter:card" content="summary_large_image">
""" + _icons_and_alternates() + """<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Jua&display=swap">
<link rel="stylesheet" href="/css/site.css">
</head>
<body>
<!-- 만든 파일 — 손으로 고치지 않는다. tools/web_rates.gd 가 게임의 뽑기 규칙(data/source/gacha.csv · gacha_seasons.csv · balance gacha)으로 만든다. -->
<header class="top">
	<div class="wrap">
		<a class="brand" href="/"><img src="/img/icon-64.png" alt="" width="34" height="34"><span>5defense</span></a>
""" + _lang_nav("ko") + """	</div>
</header>

<main class="doc">
	<div class="wrap">
		<article class="paper">
			<h1>확률 정보 · Drop Rates</h1>
			<p class="meta">게임 「5분만 버텨!」의 뽑기(확률형 아이템) 확률을 「게임산업진흥에 관한 법률」에 따라 공개합니다. 게임 상점의 [확률 보기]와 같은 값입니다.</p>
			<p class="meta" lang="en">Drop rates for every gacha banner in "Hold Out 5 Minutes!", identical to [Drop rates] in the in-game shop.</p>

"""


static func _head_one(locale: String) -> String:
	var w: Dictionary = WORDS[locale]
	var url := SITE + str(LOCALE_PAGES[locale]).trim_prefix("res://web/landing").trim_suffix("index.html")
	return """<!doctype html>
<html lang="%s">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>%s</title>
<meta name="description" content="%s">
<meta name="theme-color" content="#120f29">
<link rel="canonical" href="%s">
<meta property="og:type" content="website">
<meta property="og:site_name" content="5defense">
<meta property="og:title" content="%s">
<meta property="og:url" content="%s">
<meta property="og:image" content="%s%s">
<meta name="twitter:card" content="summary_large_image">
""" % [w["html_lang"], w["title"], w["desc"], url, w["title"], url, SITE, w["og"]] + _icons_and_alternates() + """<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Jua&display=swap">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=%s&amp;display=swap">
<link rel="stylesheet" href="/css/site.css">
</head>
<body>
<!-- 만든 파일 — 손으로 고치지 않는다. tools/web_rates.gd 가 게임의 뽑기 규칙과 글자표(texts.csv)로 만든다. -->
<header class="top">
	<div class="wrap">
		<a class="brand" href="%s"><img src="/img/icon-64.png" alt="" width="34" height="34"><span>5defense</span></a>
""" % [w["font"], w["home"]] + _lang_nav(locale) + """	</div>
</header>

<main class="doc">
	<div class="wrap">
		<article class="paper">
			<h1>%s</h1>
			<p class="meta">%s</p>

""" % [w["h1"], w["lead"]]


static func _foot() -> String:
	return """		</article>
	</div>
</main>

<footer>
	<div class="wrap">
		<span>© 2026 5defense</span>
		<nav>
			<a href="/">처음으로 · Home</a>
			<a href="/support/">고객 지원 · Support</a>
			<a href="/terms/">이용약관 · Terms</a>
			<a href="/refund/">환불 정책 · Refunds</a>
			<a href="/privacy/">개인정보 처리방침 · Privacy</a>
			<a href="/rates/">확률 정보 · Drop rates</a>
		</nav>
""" + _biz() + """	</div>
</footer>
</body>
</html>
"""


static func _foot_one(locale: String) -> String:
	var nav := ""
	for link: Array in WORDS[locale]["foot"]:
		nav += "\t\t\t<a href=\"%s\">%s</a>\n" % [link[0], link[1]]
	return """		</article>
	</div>
</main>

<footer>
	<div class="wrap">
		<span>© 2026 5defense</span>
		<nav>
""" + nav + """		</nav>
""" + _biz() + """	</div>
</footer>
</body>
</html>
"""


## 사업자 정보 (모든 언어 같은 원문 — 법에 적힌 그대로)
static func _biz() -> String:
	return "\t\t<p class=\"biz\">상호 사인포스트 · 대표자 오한빈 · 사업자등록번호 753-18-02714 · 통신판매업 신고 2026-경기안산-0170<br>[15441] 경기도 안산시 단원구 신촌1길 86, 202호 (초지동) · 전화 010-8216-9857 · <a href=\"mailto:hello@signpost.kr\">hello@signpost.kr</a> · 호스팅 제공 Akamai</p>\n"
