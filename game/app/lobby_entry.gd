## 화면 전환 때만 로비 탭과 보조 화면을 차례로 준비한다. 로비 단독 실행은 같은 순서로 한 번에 구성한다.
extends RefCounted

const Pouch := preload("res://game/app/lobby_pouch.gd")

var staged := false
var news: NewsSheet
var guide: LobbyGuide
var pouch: Pouch
var _cursor := 0


func completion() -> float:
	return clampf(float(_cursor)/(Lobby.TABS.size()+5),0.,1.)


func advance(host: Lobby) -> bool:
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
			pouch = Pouch.new(host._top_row, host._wallet_buttons["coin"], host._wallet_buttons["gem"])
			pouch.source_requested.connect(func(from: String) -> void:
				if from == Materials.RAID:
					host._boss.open())
			host.add_child(pouch)
			host._build_nav()
			host._shop_page.mount_review(host,host._safe)
		1:
			host._mount_controls()
		2:
			host._mount_rewards()
		3:
			host._mount_session()
		4:
			host._enter_home()
			news = NewsSheet.attach(host)
			GateSheet.attach(host)
			ReviewPrompt.attach(host, str(host._params.get("cleared", "")))
			guide = LobbyGuide.attach(host)
			return true
		_:
			return true
	return false


## 「새 소식」 · 「수련원 공책」 창이나 재화 주머니가 열려 있었으면 닫는다 (뒤로 가기)
func close_news() -> bool:
	return (pouch != null and pouch.shut()) or (guide != null and guide.close_book()) or (news != null and news.close())


func pages(host: Lobby) -> void:
	var summon := func(pool: String) -> void:
		host.select_tab("gacha")
		host._shop_page.show_section("gacha")
		host._gacha_page.open_pool(pool)
	host._character_page = CharacterPage.new()
	host._character_page.class_selected.connect(host._select_class)
	host._character_page.summon_requested.connect(summon.bind("character"))
	host._character_page.wings_requested.connect(host.open_wings)
	var aura := func(cls: String, weapon: String) -> void:
		var fresh := host._aura == null
		host._aura = host._raise_sheet(host._aura, AuraSheet)
		(host._aura as AuraSheet).present(cls, weapon)
		if fresh:
			(host._aura as AuraSheet).raid_requested.connect(func() -> void:
				host._aura.hide()
				host._boss.open())
	host._character_page.aura_requested.connect(aura)
	host._character_page.raid_requested.connect(func() -> void: host._boss.open())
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
	host._battle_page.elements_requested.connect(host.open_elements)
	host._tower_page = TowerPage.new()
	host._tower_page.summon_requested.connect(summon.bind("part"))
	host._tower_page.elements_requested.connect(host.open_elements)
	host._weapon_page = WeaponPage.new()
	host._weapon_page.weapon_equipped.connect(host._on_weapon_equipped)
	host._weapon_page.aura_requested.connect(aura)
	Events.aura_changed.connect(host._weapon_page.renew)
	host._weapon_page.raid_requested.connect(func() -> void: host._boss.open())
	host._weapon_page.summon_requested.connect(summon.bind("weapon"))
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
