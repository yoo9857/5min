shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

const int BLADE = 1;

uniform int part = 0;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D blade_halo : filter_linear, repeat_disable;
uniform vec2 area = vec2(1.0);
uniform vec2 blade_whole = vec2(1.0);
uniform float foot = 0.0;
uniform vec2 blade_rise = vec2(0.0, -1.0);
uniform vec3 blade_tone = vec3(1.0);
uniform float blade_power = 0.0;
uniform float blade_ember = 0.0;
uniform float cover = 0.0; // 밝은 종이 위: 더하는 빛은 보이지 않으므로 제 색을 엷게 덮는다

void fragment() {
	if (part == BLADE) {
		vec2 q = (UV - 0.5) * area;
		vec2 at = q / blade_whole + 0.5;
		vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
		COLOR = aura_blade(blade_halo, UV, q, 1.0 / area, blade_rise, texture(sheet, cell.xy + at * cell.zw).a * inside.x * inside.y, blade_tone, blade_power, blade_ember);
		float light = clamp(max(COLOR.r, max(COLOR.g, COLOR.b)), 0.0, 1.0);
		// 가장자리는 풀리고 무기 곁만 짙은 수채 번짐. 흰빛은 종이에서 보이지 않으므로 따뜻한 금빛으로
		float thick = 1.0 - exp(-1.1 * light * light);
		vec3 dye = mix(pow(blade_tone, vec3(1.8)), vec3(0.93, 0.62, 0.20), smoothstep(0.85, 1.0, min(blade_tone.r, min(blade_tone.g, blade_tone.b))));
		COLOR = mix(COLOR, vec4(dye * thick * 0.62, thick * 0.62), cover);
	} else {
		// 로비에는 땅이 없다: 발밑의 불빛을 납작하게 눌러 함께 그린다
		vec2 q = vec2((UV.x - 0.5) * area.x, (1.0 - UV.y) * area.y - foot);
		COLOR = aura_fire(q) + aura_pool(vec2(q.x, (q.y - 0.02) * 4.4), 0.60 + 0.05 * grade) * 0.9;
	}
}
