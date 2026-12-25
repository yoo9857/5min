## 잿불룡을 이길 때마다 받는 재화 한 줄: 용의 발톱 · 용의 비늘 · 붉은 보석 (준비 창과 결과 창이 같이 쓴다). 받을 것이 없으면 숨는다
class_name RaidLoot
extends HBoxContainer

const SideSkin := preload("res://game/ui/side_skin.gd")
const ICON := 36.0
const KINDS := { "claws": "claw", "scales": "scale", "gems": "gem" }


func _init() -> void:
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


## 보상 묶음 · 영수증의 claws · scales · gems 를 보여 준다
func tell(reward: Dictionary) -> void:
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	var said: Array[String] = []
	for key: String in KINDS:
		var amount := int(reward.get(key, 0))
		if amount <= 0:
			continue
		var icon := SideSkin.icon(KINDS[key], ICON)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(icon)
		var value := UiTheme.label("+%d" % amount, 25, ShopSkin.IVORY)
		value.add_theme_constant_override("outline_size", 3)
		add_child(value)
		said.append("%s %d" % [T.t("item." + str(KINDS[key])) if key != "gems" else T.t("shop.gems", [""]).strip_edges(), amount])
	accessibility_name = ", ".join(said)
	visible = not said.is_empty()


func icons() -> Array[Control]:
	var out: Array[Control] = []
	for i: int in range(0, get_child_count(), 2):
		out.append(get_child(i) as Control)
	return out
