shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool blade = false; // 무기의 빛 / 용사의 빛
uniform vec2 area = vec2(1.0); // 판의 크기 (용사 키의 배수)
uniform vec2 per = vec2(1.0);
uniform float foot = 0.0; // 판의 아래 끝에서 발밑까지

void fragment() {
	vec4 light;
	if (blade) {
		light = aura_edge(sheet, cell, (UV - 0.5) * area * per + 0.5, per);
	} else {
		light = aura_veil(vec2((UV.x - 0.5) * area.x, (1.0 - UV.y) * area.y - foot));
	}
	float a = max(light.a, 0.001);
	vec3 c = light.rgb / a;
	ALBEDO = c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878) * a;
	ALPHA = light.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
