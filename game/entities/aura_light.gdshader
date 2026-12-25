shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/entities/aura_light.gdshaderinc"

const int FIRE = 0;
const int BLADE = 1;
const int POOL = 2;
const float POOL_SHADE = 1.55; // AuraLook.SHADE 와 같은 값

uniform int part = 0; // 용사의 잔불 · 무기의 빛 · 땅의 불빛
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D blade_halo : filter_linear, repeat_disable;
uniform vec2 area = vec2(1.0); // 판의 크기 (용사 키의 배수)
uniform vec2 blade_whole = vec2(1.0); // 무기 그림의 크기 (용사 키의 배수)
uniform float foot = 0.0; // 판의 아래 끝에서 발밑까지
uniform vec2 blade_rise = vec2(0.0, -1.0);
uniform vec3 blade_tone = vec3(1.0);
uniform float blade_power = 0.0;

void fragment() {
	vec4 light;
	if (part == BLADE) {
		vec2 q = (UV - 0.5) * area;
		vec2 at = q / blade_whole + 0.5;
		vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
		light = aura_blade(blade_halo, UV, q, 1.0 / area, blade_rise, texture(sheet, cell.xy + at * cell.zw).a * inside.x * inside.y, blade_tone, blade_power);
	} else if (part == POOL) {
		// 불빛이 닿는 안쪽만 불을 그리고, 그 둘레는 눌러 어둡게 한다: 밝은 낮에도 빛이 살아 보인다
		vec2 p = (UV - 0.5) * area;
		float reach = area.x * 0.5 / POOL_SHADE;
		float far = length(p) / reach;
		light = far < 1.02 ? aura_pool(p, reach) : vec4(0.0);
		light.a = smoothstep(0.34, 0.82, far) * (1.0 - smoothstep(0.95, POOL_SHADE, far)) * (0.24 + 0.115 * grade) * show;
	} else {
		light = aura_fire(vec2((UV.x - 0.5) * area.x, (1.0 - UV.y) * area.y - foot));
	}
	// 빛은 더해지는 것이라 색 공간을 그대로 옮기면 옅은 자락이 사라지고 심지만 남는다 → 완만하게 옮겨 번짐을 살린다
	ALBEDO = pow(light.rgb, vec3(1.45)) * (part == POOL ? 3.0 : part == FIRE ? 2.1 : 1.9);
	ALPHA = light.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
