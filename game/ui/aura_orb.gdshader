// 오로라 메달의 유리 구슬: 안에서 그 단계의 불이 소용돌이친다. strength = 아직 닿지 않은 단계는 잉걸불처럼 어둡다
shader_type canvas_item;
render_mode unshaded;
#include "res://game/entities/aura_light.gdshaderinc"

uniform float strength = 1.0;
uniform float orb_seen = 1.0; // 창이 물러나거나 이름이 사라질 때
uniform float orb_holy = 0.0; // 타격 축복: 백금빛 불
uniform sampler2D orb_fire : filter_linear_mipmap, repeat_enable; // 물리로 구운 불 (art/fx/fire_wall.png: 여섯 칸 × 네 장)

float orb_frame(vec2 at, float index) {
	vec4 four = textureLod(orb_fire, vec2(at.x, (floor(index * 0.25) + clamp(at.y, 0.01, 0.99)) / 6.0), 1.5);
	return dot(four, vec4(equal(vec4(mod(index, 4.0)), vec4(0.0, 1.0, 2.0, 3.0))));
}

float orb_heat(vec2 at) {
	float frame = clock * 17.0;
	float index = mod(floor(frame), 24.0);
	return mix(orb_frame(at, index), orb_frame(at, mod(index + 1.0, 24.0)), fract(frame)) * 1.5;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float far = length(q);
	float bulge = sqrt(max(0.0, 1.0 - far * far));
	vec2 p = q / (0.55 + 0.75 * bulge);
	// 의식의 불 · 방의 촛불과 같은 붓: 진한 테두리 · 호박색 몸통 · 크림색 심지가 또렷이 나뉜다
	float heat = orb_heat(vec2(0.5 + p.x * 0.17, clamp(0.90 - (0.62 - p.y * 0.62) * 0.66, 0.0, 0.95)));
	float two = smoothstep(1.5, 2.0, grade);
	float three = smoothstep(2.5, 3.0, grade);
	vec3 rim = mix(mix(vec3(0.62, 0.21, 0.05), vec3(0.66, 0.31, 0.05), two), vec3(0.58, 0.12, 0.04), three);
	vec3 amber = mix(mix(vec3(1.0, 0.52, 0.15), vec3(1.0, 0.64, 0.18), two), vec3(1.0, 0.38, 0.12), three);
	vec3 heart = mix(mix(vec3(1.0, 0.76, 0.36), vec3(1.0, 0.84, 0.44), two), vec3(1.0, 0.66, 0.29), three);
	rim = mix(rim, vec3(0.70, 0.36, 0.07), orb_holy);
	amber = mix(amber, vec3(1.0, 0.71, 0.25), orb_holy);
	heart = mix(heart, vec3(1.0, 0.87, 0.55), orb_holy);
	// 신성한 불은 더 가득 찬다
	heat += 0.16 * orb_holy * smoothstep(-0.6, 0.9, q.y);
	vec3 tone = rim * (0.16 + 0.30 * smoothstep(-0.9, 0.9, q.y));
	tone = mix(tone, rim, smoothstep(0.05, 0.13, heat));
	tone = mix(tone, amber, smoothstep(0.13, 0.24, heat));
	tone = mix(tone, heart, smoothstep(0.30, 0.56, heat));
	tone = mix(tone, vec3(1.0, 0.96, 0.82), smoothstep(0.60, 0.74, heat));
	tone *= min(strength, 1.12);
	tone += rim * pow(far, 5.0) * 0.45 * strength;
	// 신성한 불의 한가운데에는 작은 별이 숨 쉰다
	float star = exp(-abs(q.x) * 15.0 - abs(q.y) * 3.4) + exp(-abs(q.y) * 15.0 - abs(q.x) * 3.4);
	tone += vec3(1.0, 0.92, 0.70) * star * orb_holy * min(strength, 1.12) * (0.55 + 0.12 * sin(clock * 2.3));
	tone *= 0.35 + 0.65 * smoothstep(0.0, 0.5, bulge);
	// 유리의 윤: 위쪽 왼편의 밝은 점과 아래 가장자리의 되비침
	vec2 spot = (q - vec2(-0.34, -0.46)) / vec2(0.34, 0.20);
	tone += vec3(1.0, 0.97, 0.90) * exp(-dot(spot, spot) * 2.2) * 0.55;
	tone += vec3(1.0, 0.85, 0.62) * smoothstep(0.70, 0.95, far) * smoothstep(0.25, 0.95, q.y) * 0.28;
	COLOR = vec4(tone, (1.0 - smoothstep(0.93, 1.0, far)) * orb_seen);
}
