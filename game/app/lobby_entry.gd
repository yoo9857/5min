## 화면 전환 때만 로비 탭과 보조 화면을 차례로 준비한다. 로비 단독 실행은 같은 순서로 한 번에 구성한다.
## 탭 하나도 한 프레임에 다 지으면 로딩 화면이 0.1초(폰은 0.4초)씩 멈춘다 → 화면마다 제 일을 여러 단계로 맡기고(core/slices.gd) 여기서 하나씩 꺼내 한다.
extends RefCounted

const Pouch := preload("res://game/app/lobby_pouch.gd")
const Windows := preload("res://game/app/lobby_windows.gd")
const Slices := preload("res://core/slices.gd")

var staged := false
## 기다리는 일이 없다: 로비는 늘 할 일이 남아 있다 (FieldEntry 와 같은 약속)
var waiting := false
var news: NewsSheet
var guide: LobbyGuide
var pouch: Pouch
## 위 막대의 톱니바퀴 (가이드북의 새 장을 알리는 쪽지가 여기서 나온다)
var gear: Button
var _cursor := 0


func completion() -> float:
	return clampf(float(_cursor)/(Lobby.TABS.size()+5),0.,1.)


func advance(host: Lobby) -> bool:
	if _cursor == 0:
		Slices.start(staged)
	if Slices.step():
		return false
	var index := _cursor
	_cursor += 1
	if index < Lobby.TABS.size():
		var page: Control = host._pages[Lobby.TABS[index].id]
		page.hide()
		host._page_host.add_child(page)
		return false
	match index-Lobby.TABS.size():
		0:
			host._build_top_bar()
			Slices.build([_hang.bind(host), host._build_nav, func() -> void: host._shop_page.mount_review(host,host._safe)])
		1:
			Windows.controls(host)
		2:
			Windows.rewards(host)
		3:
			Windows.session(host)
		4:
			host._enter_home()
			Slices.build([_welcome.bind(host)])
		_:
			Slices.start(false)
			return true
	return false


## 위 막대의 재화 주머니
func _hang(host: Lobby) -> void:
	pouch = Pouch.new(host._top_row, host._wallet_buttons["coin"], host._wallet_buttons["gem"])
	pouch.source_requested.connect(func(from: String) -> void:
		if from == Materials.RAID:
			host._boss.open())
	host.add_child(pouch)


func _welcome(host: Lobby) -> void:
	news = NewsSheet.attach(host)
	GateSheet.attach(host)
	ReviewPrompt.attach(host, str(host._params.get("cleared", "")))
	guide = LobbyGuide.attach(host)


## 뽑기 탭의 그 뽑기로
func summon(host: Lobby, pool: String) -> void:
	host.select_tab("gacha")
	host._shop_page.show_section("gacha")
	host._gacha_page.open_pool(pool)


## 「새 소식」 창 · 가이드북이나 재화 주머니가 열려 있었으면 닫는다 (뒤로 가기)
func close_news() -> bool:
	return LobbyGuide.EnhanceRite.pass_over() or (pouch != null and pouch.shut()) or (guide != null and guide.close_book()) or (news != null and news.close())


func pages(host: Lobby) -> void:
	host._character_page = CharacterPage.new()
	host._character_page.class_selected.connect(host._select_class)
	host._character_page.summon_requested.connect(summon.bind(host, "character"))
	var aura := func(cls: String, weapon: String, slot: String) -> void:
		var fresh := host._aura == null
		host._aura = host._raise_sheet(host._aura, AuraSheet)
		(host._aura as AuraSheet).present(cls, weapon, slot)
		if fresh:
			(host._aura as AuraSheet).raid_requested.connect(func() -> void:
				host._aura.hide()
				host._boss.open())
	host._character_page.aura_requested.connect(aura)
	Events.aura_changed.connect(host._character_page.refresh_look)
	host._battle_page = BattlePage.new()
	host._battle_page.start_requested.connect(host._on_start)
	host._battle_page.ranking_requested.connect(func() -> void: host._ranking.open())
	host._battle_page.attendance_requested.connect(host.open_attendance)
	host._battle_page.daily_requested.connect(host.open_daily)
	host._battle_page.event_requested.connect(host.open_events)
	host._battle_page.invite_requested.connect(host.open_invite)
	host._battle_page.mail_requested.connect(host.open_mail)
	host._battle_page.endless_requested.connect(host.start_endless)
	host._battle_page.boss_requested.connect(func() -> void: host._boss.open())
	host._battle_page.elements_requested.connect(func(_element: String) -> void: guide.open_match())
	host._tower_page = TowerPage.new()
	host._tower_page.summon_requested.connect(summon.bind(host, "part"))
	host._tower_page.elements_requested.connect(host.open_elements)
	host._weapon_page = WeaponPage.new()
	host._weapon_page.weapon_equipped.connect(host._on_weapon_equipped)
	host._weapon_page.aura_requested.connect(aura)
	Events.aura_changed.connect(host._weapon_page.renew)
	host._weapon_page.summon_requested.connect(summon.bind(host, "weapon"))
	host._shop_page = ShopPage.new()
	for notice: Signal in [host._character_page.notice_requested, host._battle_page.notice_requested, host._weapon_page.notice_requested, host._shop_page.notice_requested]:
		notice.connect(host.show_notice)
	host._shop_page.earn_requested.connect(func(id: String) -> void:
		if id == "attendance":
			host.open_attendance()
		elif id == "daily":
			host.open_daily()
		else:
			host.open_events(id))
	host._shop_page.purchased.connect(func(_id: String) -> void:
		host._refresh_wallet()
		host._refresh_vip())
