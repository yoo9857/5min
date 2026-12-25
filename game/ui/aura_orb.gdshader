// 오로라 메달의 유리 구슬: 안에서 그 단계의 불이 소용돌이친다. strength = 아직 닿지 않은 단계는 잉걸불처럼 어둡다
shader_type canvas_item;
render_mode unshaded;
#include "res://game/entities/aura_light.gdshaderinc"

uniform float strength = 1.0;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float far = length(q);
	float bulge = sqrt(max(0.0, 1.0 - far * far));
	vec2 p = q / (0.55 + 0.75 * bulge);
	float swirl = aura_mist(p * 2.3 + vec2(0.35 * sin(clock * 0.7), clock * 1.15));
	float fine = aura_mist(p * 5.2 + vec2(swirl * 1.8, clock * 2.1));
	float fire = clamp(swirl * 0.72 + fine * 0.42 + q.y * 0.42 - 0.12, 0.0, 1.0);
	vec3 tone = aura_heat(smoothstep(0.18, 0.95, fire) * 0.95) * (0.16 + 1.10 * fire * fire) * strength;
	tone += aura_heat(0.4) * pow(far, 5.0) * 0.45 * strength;
	tone *= 0.35 + 0.65 * smoothstep(0.0, 0.5, bulge);
	// 유리의 윤: 위쪽 왼편의 밝은 점과 아래 가장자리의 되비침
	vec2 spot = (q - vec2(-0.34, -0.46)) / vec2(0.34, 0.20);
	tone += vec3(1.0, 0.97, 0.90) * exp(-dot(spot, spot) * 2.2) * 0.55;
	tone += vec3(1.0, 0.85, 0.62) * smoothstep(0.70, 0.95, far) * smoothstep(0.25, 0.95, q.y) * 0.28;
	COLOR = vec4(tone, 1.0 - smoothstep(0.93, 1.0, far));
}
