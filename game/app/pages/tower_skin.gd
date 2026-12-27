## 타워 책이 다른 화면과 함께 쓰는 조각: 조합 문장 · 부품의 대표 효과 · 특성 이름표. 종이에 맞춘 잉크는 tower_print.reprint 가 입힌다.
extends RefCounted

const Effects := preload("res://game/app/pages/combo_effects.gd")
const INK := Color("100d20")
const RANK := {"legend":Color("ffcf60"), "epic":Color("e6a5ff"), "rare":Color("83d9ff"), "common":Color("c7d5e7")}


static func medallion(c: Control, recipe: String, at: Vector2, diameter: float) -> void:
	if not Effects.SETS.has(recipe):
		return
	var data: Array = Effects.SETS[recipe]
	var index: int = data[0]
	var extent := Vector2.ONE*diameter
	var source := Rect2(Vector2(index%4,floorf(index/4.))*256.,Vector2.ONE*256.)
	c.draw_circle(at,diameter*0.57,INK,true,-1.,true)
	c.draw_arc(at,diameter*0.52,0.,TAU,32,data[2],1.7,true)
	c.draw_texture_rect_region(Effects.CRESTS,Rect2(at-extent*0.5,extent),source)


static func role(part: Dictionary) -> String:
	if TowerPage.ATTACK_KEYS.has(part.get("attack","")):
		return T.t(TowerPage.ATTACK_KEYS[part.attack])
	if str(part.get("element","")) != "":
		return Affinity.name_of(str(part.element))
	var mods := TowerCraft.parse_mods(str(part.get("mods","")))
	if mods.is_empty():
		return ""
	match str(mods[0].stat):
		"crit_chance": return T.t("tower.role.crit")
		"extra_targets": return T.t("tower.role.chain")
		"interval": return T.t("tower.role.speed")
		"range": return T.t("tower.stat.range")
		"damage": return T.t("tower.stat.damage")
		"slow_ratio", "slow_sec": return T.t("tower.attack.slow")
		"splash": return T.t("tower.role.blast")
	return ""


static func tag(txt: String, color: Color) -> Label:
	var label := UiTheme.label(txt,TowerPage.TAG_FONT,color)
	label.add_theme_stylebox_override("normal", UiTheme.box(color.lerp(Color("071124"),0.84),color.darkened(0.44),1,3,5))
	label.add_theme_constant_override("outline_size",2)
	return label


## 속성 이름표: 메달 + 이름, 속성의 색. pressed 를 주면 눌리는 이름표 (속성표 열기)
static func element_tag(id: String, pressed := Callable()) -> Label:
	var badge := ElementMedal.pin(tag(Affinity.name_of(id),Affinity.color(id)),id,TowerPage.TAG_FONT+4.0)
	if pressed.is_valid():
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		badge.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				Sfx.play("click")
				pressed.call())
	return badge


static func wipe(container: Control) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


## before 가 비었으면 지금 타워의 특성을 모두, 있으면 부품을 바꿔서 달라지는 특성만 표시한다.
static func traits(container: Container, after: Dictionary, before: Dictionary, compact := false) -> void:
	var equipped := before.is_empty()
	if equipped:
		before = after
	for stat: String in ["extra_targets", "splash", "crit_chance", "slow_ratio", "slow_sec", "ramp"]:
		var a := float(before[stat])
		var b := float(after[stat])
		if stat == "slow_sec":
			if compact:
				continue
			if float(before["slow_ratio"]) <= 0.0:
				a = 0.0
			if float(after["slow_ratio"]) <= 0.0:
				b = 0.0
		if (equipped and b <= 0.0) or (not equipped and is_equal_approx(a, b)):
			continue
		var caption := ""
		match stat:
			"extra_targets":
				caption = T.t("tower.trait.chain", [int(b)])
			"splash":
				caption = T.t("tower.trait.splash", [String.num(b, 2)])
			"slow_sec":
				caption = T.t("tower.trait.duration", [String.num(b, 2)])
			"slow_ratio":
				caption = T.t("tower.trait.slow", [String.num(b * 100.0, 1) + "%"])
			"crit_chance":
				caption = T.t("tower.trait.crit", [String.num(b * 100.0, 1) + "%"])
			"ramp":
				caption = T.t("tower.trait.ramp", [String.num(b * 100.0, 1) + "%"])
		if not equipped:
			caption = ("↑ " if b > a else "↓ ") + caption
		container.add_child(tag(caption, TowerPage.TAG_BONUS if b >= a else Color("f3a58c")))
