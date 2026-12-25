shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://game/entities/wing_kiss.gdshaderinc"

void vertex() {
	kiss_at = VERTEX;
}

void fragment() {
	COLOR = vec4(wing_kiss(TEXTURE, UV, texture(TEXTURE, UV)), 1.0);
}
