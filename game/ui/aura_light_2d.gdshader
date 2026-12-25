shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool blade = false;
uniform vec2 area = vec2(1.0);
uniform vec2 per = vec2(1.0);
uniform float foot = 0.0;

void fragment() {
	if (blade) {
		COLOR = aura_edge(sheet, cell, (UV - 0.5) * area * per + 0.5, per);
	} else {
		COLOR = aura_veil(vec2((UV.x - 0.5) * area.x, (1.0 - UV.y) * area.y - foot));
	}
}
