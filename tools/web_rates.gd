## 웹사이트 확률 정보 페이지(web/landing/rates/index.html)를 게임의 뽑기 규칙(Gacha.rates)으로 만든다 → 게임 안 [확률 보기]와 같은 값.
## 「게임산업진흥에 관한 법률」: 확률형 아이템의 확률은 게임 안과 홈페이지에 공개한다. 뽑기 표 · 시즌 · 천장을 고치면 다시 만든다:
##   <godot> --headless --path . res://tools/web_rates.tscn
## tests/test_runner.gd (test_legal) 가 지금 파일이 html() 과 같은지 본다 — 다시 안 만들면 테스트가 실패한다.
class_name WebRates
extends Node

const PATH := "res://web/landing/rates/index.html"
## 어느 시즌에도 들지 않는 날 (시즌이 없을 때의 표)
const NO_SEASON := "2000-01-01"
const CURRENCY := { "gems": ["보석", "gems"], "coins": ["코인", "coins"] }


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(html())
	f.close()
	print("rates: ", ProjectSettings.globalize_path(PATH))
	get_tree().quit(0)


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


## 묶음마다 표 하나 (지금 Gacha.date_override 의 시즌 기준)
static func _tables(ko: Dictionary, en: Dictionary, indent: String) -> String:
	var out := PackedStringArray()
	for pool: String in Gacha.POOLS:
		out.append("%s<h3>%s · %s</h3>\n%s<table>\n%s\t<tr><th>물건 · Item</th><th>등급 · Rarity</th><th>확률 · Rate</th></tr>\n" % [indent, ko["pool." + pool], en["pool." + pool], indent, indent])
		for row: Dictionary in Gacha.rates(pool):
			var item := str(row["item"])
			var key := pool + ":" + item
			var star := "★ " if bool(row["pickup"]) else ""
			out.append("%s\t<tr><td>%s%s <small lang=\"en\">%s</small></td><td>%s · %s</td><td>%.2f%%</td></tr>\n" % [
				indent, star, _esc(str(ko[key])), _esc(str(en[key])), ko["rarity." + str(row["rarity"])], en["rarity." + str(row["rarity"])], float(row["percent"])])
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
<link rel="icon" href="/img/icon-32.png" sizes="32x32">
<link rel="apple-touch-icon" href="/img/icon-180.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Jua&display=swap">
<link rel="stylesheet" href="/css/site.css">
</head>
<body>
<!-- 만든 파일 — 손으로 고치지 않는다. tools/web_rates.gd 가 게임의 뽑기 규칙(data/source/gacha.csv · gacha_seasons.csv · balance gacha)으로 만든다. -->
<header class="top">
	<div class="wrap">
		<a class="brand" href="/"><img src="/img/icon-64.png" alt="" width="34" height="34"><span>5defense</span></a>
	</div>
</header>

<main class="doc">
	<div class="wrap">
		<article class="paper">
			<h1>확률 정보 · Drop Rates</h1>
			<p class="meta">게임 「5분만 버텨!」의 뽑기(확률형 아이템) 확률을 「게임산업진흥에 관한 법률」에 따라 공개합니다. 게임 상점의 [확률 보기]와 같은 값입니다.</p>
			<p class="meta" lang="en">Drop rates for every gacha banner in "Hold Out 5 Minutes!", identical to [Drop rates] in the in-game shop.</p>

"""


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
		<p class="biz">상호 사인포스트 · 대표자 오한빈 · 사업자등록번호 753-18-02714 · 통신판매업 신고 2026-경기안산-0170<br>[15441] 경기도 안산시 단원구 신촌1길 86, 202호 (초지동) · 전화 010-8216-9857 · <a href="mailto:hello@signpost.kr">hello@signpost.kr</a> · 호스팅 제공 Akamai</p>
	</div>
</footer>
</body>
</html>
"""
