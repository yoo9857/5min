## 용사 · 무기 책의 [강화] 단추와 그 값 (단계 · 코인 · 같은 물건이나 발톱). show_item(묶음, id) 로 채우고, 강화하면 enhanced(묶음, id, 새 단계).
class_name LoadoutBox
extends VBoxContainer

signal enhance_started(item: String)
signal materials_short(item: String, reason: String)
signal enhanced(pool: String, item: String, level: int)
signal notice_requested(text: String)

const CollectionPrice := preload("res://game/ui/collection_price.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const BUTTON_HEIGHT := 90.0

var enhance_button: LobbyButton
var _price: CollectionPrice
var _waiting := false
var _pool := ""
var _item := ""


func _ready() -> void:
	enhance_button = LobbyButton.new()
	enhance_button.focus_mode = Control.FOCUS_NONE
	enhance_button.custom_minimum_size.y = BUTTON_HEIGHT
	enhance_button.pressed.connect(_on_enhance)
	add_child(enhance_button)
	_price = CollectionPrice.new()
	ShopSkin.place(enhance_button, _price, 46, 0, -48, -2)
	Profile.currency_changed.connect(_on_currency)


func _on_currency(key: String, _amount: int) -> void:
	if key in ["coins", "claws"] and not _waiting and is_visible_in_tree():
		refresh()


func show_item(pool: String, item: String) -> void:
	_pool = pool
	_item = item
	refresh()


func refresh() -> void:
	if _price == null or _item == "":
		return
	var level := Enhance.level(_pool, _item)
	enhance_button.disabled = _waiting or not Profile.has(_pool, _item) or level >= Enhance.max_level()
	_price.display(enhance_button, _item, level, _pool)


## [강화]: Backend 에 요청하고 돌아오면 결과 (기다리는 동안 단추를 잠근다)
func _on_enhance() -> void:
	if _waiting:
		return
	_waiting = true
	enhance_button.disabled = true
	enhance_started.emit(_item)
	refresh()
	Backend.enhance(_pool, _item, _on_enhanced.bind(_pool, _item))


func _on_enhanced(result: Dictionary, pool: String, item: String) -> void:
	_waiting = false
	var why := str(result.get("error", ""))
	match why:
		Enhance.OK:
			Sfx.play("supply")
			enhanced.emit(pool, item, Enhance.level(pool, item))
		Enhance.ERR_COINS, Enhance.ERR_DUPES, Enhance.ERR_CLAWS:
			Sfx.play("deny")
			materials_short.emit(item, why)
		Enhance.ERR_MAX, Enhance.ERR_LOCKED:
			Sfx.play("deny")
		_:
			Sfx.play("deny")
			notice_requested.emit(NetText.error(why))
	refresh()
