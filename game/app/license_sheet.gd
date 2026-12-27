## 「오픈소스 라이선스」 창 (설정 → 약관 · 정책): 엔진(Godot, MIT)과 그 안의 부품 · 글꼴 셋(OFL)의 저작권 표시와 전문. 이 글을 앱에 담는 것이 그 라이선스들의 조건이다.
## 엔진의 것은 엔진이 스스로 알려 주므로 버전을 올려도 따로 고치지 않는다. 글꼴을 더하면 FONTS 에 (내보내기에는 include_filter 의 art/fonts/*.txt 로 담긴다)
class_name LicenseSheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
const HEIGHT := 860.0
const RULE := "\n\n────────────\n\n"
const FONTS := {
	"Jua": "Copyright 2018 The Jua Project Authors",
	"M PLUS Rounded 1c": "Copyright 2016 The Rounded M+ Project Authors",
	"ZCOOL KuaiLe": "Copyright 2018 The ZCOOL KuaiLe Project Authors (https://github.com/googlefonts/zcool-kuaile)",
}
const OFL := "res://art/fonts/OFL.txt"

var words: RichTextLabel


## over 위에 한 장 얹는다. 닫으면 사라진다 (긴 글을 붙들고 있지 않는다)
static func open(over: Control) -> LicenseSheet:
	var sheet := LicenseSheet.new()
	sheet.z_index = 1
	over.add_child(sheet)
	sheet.visibility_changed.connect(func() -> void:
		if not sheet.visible:
			sheet.queue_free())
	return sheet


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate := Opt.Plate.new(14)
	Opt.mount(self, "settings", T.t("legal.licenses")).add_child(plate)
	words = RichTextLabel.new()
	words.threaded = true
	words.custom_minimum_size.y = HEIGHT
	words.gui_input.connect(_drag)
	words.add_theme_font_size_override("normal_font_size", 18)
	words.add_theme_color_override("default_color", Opt.IVORY)
	words.add_text(notice())
	plate.add_child(words)


## RichTextLabel 은 바퀴로만 넘어간다: 손가락(마우스로도 들어온다)으로 밀면 따라 움직이게
func _drag(event: InputEvent) -> void:
	var move := event as InputEventMouseMotion
	if move != null and move.button_mask & MOUSE_BUTTON_MASK_LEFT:
		words.get_v_scroll_bar().value -= move.relative.y


static func notice() -> String:
	var out := PackedStringArray(["Godot Engine\nhttps://godotengine.org/license\n\n" + Engine.get_license_text()])
	var fonts := PackedStringArray()
	for font: String in FONTS:
		fonts.append("%s\n%s" % [font, FONTS[font]])
	out.append("Fonts (SIL Open Font License 1.1)\n\n" + "\n\n".join(fonts) + "\n\n" + FileAccess.get_file_as_string(OFL))
	var parts := PackedStringArray()
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part["parts"]:
			parts.append("%s\n© %s\n%s" % [part["name"], "\n© ".join(PackedStringArray(piece["copyright"])), piece["license"]])
	out.append("Third-party components\n\n" + "\n\n".join(parts))
	var texts := Engine.get_license_info()
	for id: String in texts:
		out.append("%s\n\n%s" % [id, texts[id]])
	return RULE.join(out)
