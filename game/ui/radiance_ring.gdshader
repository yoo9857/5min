// 빛의 장비 칸의 테두리에서 타오르는 불: 찬 단계(grade)만큼 높이 일고, 위쪽이 길게 솟는다. 고르면(chosen) 더 밝다
shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://game/entities/aura_light.gdshaderinc"

uniform float ring_at = 0.52; // 테두리의 반지름 (이 네모 반쪽의 배수)
uniform float force = 0.0;
uniform float flame_tall = 1.0; // 불의 키 (작은 칸은 낮춘다)
uniform float beat = 0.0; // 1 = 막 단계가 올랐다

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = max(0.001, length(p));
	float up = max(0.0, -p.y / r);
	float tall = (0.17 + 0.075 * grade + 0.25 * beat) * flame_tall * (0.50 + 0.95 * up);
	float d = (r - ring_at) / tall;
	vec2 q = p * vec2(4.6, 3.0) + vec2(0.0, clock * 1.7);
	float bend = aura_mist(q * 0.7 + 7.0);
	float torn = aura_mist(q + vec2(bend * 1.4, 0.0)) * 0.62 + aura_mist(q * 2.3 + vec2(0.0, clock * 1.3)) * 0.38;
	float fire = clamp(torn * 3.3 - 0.62 - max(d, 0.0) * 1.30, 0.0, 1.0);
	float halo = exp(-max(r - ring_at, 0.0) * 4.2) * 0.62;
	float inside = smoothstep(ring_at - 0.10, ring_at, r);
	float out_of = 1.0 - smoothstep(0.82, 1.0, r);
	vec3 tone = aura_heat(clamp(0.12 + fire * 0.62 - max(d, 0.0) * 0.18, 0.0, 1.0)) * fire * 1.30 + aura_heat(0.42) * halo;
	COLOR = vec4(tone * inside * out_of * force * (0.92 + 0.08 * sin(clock * 6.0)), 1.0);
}
