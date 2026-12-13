## 소환 영상 촬영용. 검증 프로필로 로비 · 무대의 반응과 고정된 두 결과 · 다시 보기를 재생한다.
## godot --path . --resolution 720x1280 --fixed-fps 60 --write-movie evidence/gacha_reel.avi res://tools/verify/gacha_reel.tscn
extends ColorRect

const POOL := "character"
const WAIT_SEC := 0.75
const HOLD_SEC := 1.4
const FADE_SEC := 0.22
const TEN: Array[String] = [
	"swordsman", "druid", "lancer", "knight", "priest",
	"berserker", "mage", "swordsman", "knight", "lancer",
]

var _page: GachaPage
var _reveal: GachaReveal
var _fade := ColorRect.new()
var _elapsed := 0.0
var _held := 0.0
var _intro := 0
var _replaying := false


func _ready() -> void:
	Profile.open("user://verify_gacha_reel.json")
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 6400, "gems": 1500 }
	Gacha.date_override = "2026-12-15"
	TranslationServer.set_locale("ko")
	get_viewport().gui_disable_input = true
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "gacha" })
	add_child(lobby)
	_page = lobby._gacha_page
	_reveal = _page.reveal
	_fade.color = Color.BLACK
	_fade.z_index = _reveal.z_index + 1
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _preview() -> void:
	match _intro:
		0:
			if _elapsed >= 1.35:
				_page.open_pool(POOL)
				_intro += 1
		1:
			if _elapsed >= 2.25:
				_page.stage.react()
				_intro += 1
		2:
			if _elapsed >= 4.35:
				_page.stage.step(1)
				_intro += 1
		3:
			if _elapsed >= 5.1:
				_page.stage.react()
				_intro += 1
		4:
			if _elapsed >= 6.9:
				_intro += 1
				_play([{ "item": "pyromancer", "rarity": "legend", "new": true, "count": 1 }])


func _play(items: Array[Dictionary]) -> void:
	_elapsed = 0.0
	_held = 0.0
	_reveal.set_again(T.t("gacha.result.again"), str(Gacha.cost(POOL, items.size())), Gacha.currency(POOL), true)
	_reveal.play(POOL, items)


func _ten_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var counts := { "swordsman": 1, "knight": 1 }
	for id: String in TEN:
		var count := int(counts.get(id, 0)) + 1
		counts[id] = count
		items.append({ "item": id, "rarity": "epic" if id == "mage" else "rare",
				"pickup": id == "mage", "new": count == 1, "count": count })
	return items


func _process(delta: float) -> void:
	_elapsed += delta
	_fade.modulate.a = 1.0 - smoothstep(0.0, FADE_SEC, _elapsed)
	if _intro < 5:
		_preview()
		return
	if _reveal.is_waiting() and _elapsed >= WAIT_SEC:
		_reveal.open()
	if not _reveal.is_done():
		return
	_held += delta
	if _reveal.item_count() > 1 and _held >= HOLD_SEC and not _replaying:
		_replaying = true
		_held = 0.0
		_reveal.inspect_hero(1)
		return
	var hold := 2.7 if _replaying else HOLD_SEC
	_fade.modulate.a = smoothstep(hold, hold + FADE_SEC, _held)
	if _held >= hold + FADE_SEC:
		if _reveal.item_count() == 1:
			_play(_ten_items())
		else:
			get_tree().quit()
