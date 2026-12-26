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
uniform float cover = 0.0; // 밝은 종이 위: 더하는 빛은 보이지 않으므로 제 색을 엷게 덮는다

void fragment() {
	if (part == BLADE) {
		vec2 q = (UV - 0.5) * area;
		vec2 at = q / blade_whole + 0.5;
		vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
		COLOR = aura_blade(blade_halo, UV, q, 1.0 / area, blade_rise, texture(sheet, cell.xy + at * cell.zw).a * inside.x * inside.y, blade_tone, blade_power);
		if (cover > 0.0) {
			// 종이 위의 수채 번짐: 날 곁은 맑고 밝게, 밖으로 갈수록 짙고 옅게 풀린다.
			vec3 soft = texture(blade_halo, UV + (aura_mist(q * 7.0 - blade_rise * clock * 0.4) - 0.5) * 0.03 / area).rgb;
			float wash = clamp(soft.b * 0.42 + soft.g * 0.30, 0.0, 0.62) * (0.80 + 0.30 * aura_mist(q * 12.0 - blade_rise * clock * 0.7)) * (0.35 + 0.65 * min(blade_power, 1.0)) * show;
			bool pale = min(blade_tone.r, min(blade_tone.g, blade_tone.b)) > 0.85;
			vec3 dye = pale ? vec3(0.93, 0.62, 0.20) : pow(blade_tone, vec3(1.8));
			dye = mix(dye * 0.92, mix(dye, vec3(1.0, 0.98, 0.90), 0.62), smoothstep(0.30, 0.95, soft.r + soft.g * 0.35));
			vec4 paper = vec4(dye * wash, wash);
			paper.rgb += COLOR.rgb * 0.22 * flare;
			COLOR = mix(COLOR, paper, cover);
		}
	} else {
		// 로비에는 땅이 없다: 발밑의 불빛을 납작하게 눌러 함께 그린다
		vec2 q = vec2((UV.x - 0.5) * area.x, (1.0 - UV.y) * area.y - foot);
		COLOR = aura_fire(q) + aura_pool(vec2(q.x, (q.y - 0.02) * 4.4), 0.92 + 0.10 * grade) * vec4(0.80, 0.56, 0.40, 0.0);
	}
}
