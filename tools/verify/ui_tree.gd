## 화면 구조 기록: 노드 하나하나의 종류 · 자리(화면 좌표) · 보임 · 글자 · 글자 크기와 색 · 테두리 그림 · 값을 순서대로 적는다.
## 사진은 뒤에서 움직이는 전장 때문에 매번 조금씩 다르지만, 이 기록은 화면 코드만 따라가므로 리팩토링 전후를 줄 단위로 비교할 수 있다.
## hud_shots 가 사진마다 <이름>.tree.json 으로 남긴다. 비교: python tools/verify/ui_tree_diff.py <전 폴더> <후 폴더>
extends RefCounted


static func dump(root: Node) -> Array:
	var out: Array = []
	_walk(root, "", out)
	return out


static func _walk(node: Node, path: String, out: Array) -> void:
	var i := 0
	for child: Node in node.get_children():
		var p := "%s/%d" % [path, i]
		i += 1
		if child.is_queued_for_deletion():
			continue
		out.append(_describe(child, p))
		_walk(child, p, out)


static func _describe(n: Node, path: String) -> Dictionary:
	var d := { "path": path, "class": n.get_class() }
	var script := n.get_script() as Script
	if script != null:
		d["script"] = script.resource_path.get_file()
	if n is CanvasItem:
		var ci := n as CanvasItem
		d["visible"] = ci.is_visible_in_tree()
		d["modulate"] = _color(ci.modulate)
		d["self_modulate"] = _color(ci.self_modulate)
		d["z"] = ci.z_index
	if n is Control:
		var c := n as Control
		var r := c.get_global_rect()
		d["rect"] = [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]
		d["scale"] = [snappedf(c.scale.x, 0.001), snappedf(c.scale.y, 0.001)]
		d["mouse"] = c.mouse_filter
		d["min"] = [snappedf(c.custom_minimum_size.x, 0.1), snappedf(c.custom_minimum_size.y, 0.1)]
	elif n is Node2D:
		var n2 := n as Node2D
		d["pos"] = [snappedf(n2.global_position.x, 0.1), snappedf(n2.global_position.y, 0.1)]
		d["rot"] = snappedf(n2.rotation, 0.001)
	if n is Label:
		var l := n as Label
		d["text"] = l.text
		_font(l, d)
		d["align"] = [l.horizontal_alignment, l.vertical_alignment]
		d["clip"] = l.clip_text
		d["wrap"] = l.autowrap_mode
		d["box"] = _box(l.get_theme_stylebox("normal"))
	if n is Button:
		var b := n as Button
		d["text"] = b.text
		d["disabled"] = b.disabled
		_font(b, d)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			d["box_" + state] = _box(b.get_theme_stylebox(state))
	if n is PanelContainer or n is Panel:
		d["box"] = _box((n as Control).get_theme_stylebox("panel"))
	if n is Range:
		var rg := n as Range
		d["range"] = [rg.min_value, rg.max_value, rg.value, rg.step]
	if n is TextureRect:
		var t := (n as TextureRect).texture
		d["texture"] = t.resource_path if t != null else ""
	if n is ColorRect:
		d["color"] = _color((n as ColorRect).color)
	if n is BoxContainer:
		d["sep"] = (n as BoxContainer).get_theme_constant("separation")
	return d


static func _font(c: Control, d: Dictionary) -> void:
	d["font_size"] = c.get_theme_font_size("font_size")
	d["font_color"] = _color(c.get_theme_color("font_color"))
	d["outline"] = c.get_theme_constant("outline_size")


static func _box(box: StyleBox) -> Dictionary:
	if box == null:
		return {}
	var d := { "class": box.get_class(), "margin": [box.content_margin_left, box.content_margin_top, box.content_margin_right, box.content_margin_bottom] }
	if box is StyleBoxTexture:
		var st := box as StyleBoxTexture
		d["texture"] = st.texture.resource_path if st.texture != null else ""
		d["tint"] = _color(st.modulate_color)
	elif box is StyleBoxFlat:
		var sf := box as StyleBoxFlat
		d["bg"] = _color(sf.bg_color)
		d["edge"] = _color(sf.border_color)
	return d


static func _color(c: Color) -> Array:
	return [snappedf(c.r, 0.01), snappedf(c.g, 0.01), snappedf(c.b, 0.01), snappedf(c.a, 0.01)]
