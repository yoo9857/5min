shader_type canvas_item;
render_mode unshaded;

#include "res://game/app/pages/summon_sample.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = card_sample(TEXTURE, UV, TEXTURE_PIXEL_SIZE) * tint;
}
