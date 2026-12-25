// 빛의 장비 창의 빛줄기: 칸에서 용사에게 흘러드는 불의 강. UV.x = 칸(0) → 몸(1), UV.y = 줄기의 폭, 꼭짓점 색 = 칸의 빛깔 · 세기
shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://game/entities/aura_light.gdshaderinc"

uniform float surge = 0.0; // 1 = 막 빛이 몰려간다

void fragment() {
	float along = UV.x;
	float side = (UV.y - 0.5) * 2.0;
	float run = clock * (0.55 + 0.9 * surge);
	// 가닥 둘이 서로 감기며 흐른다
	float sway = (aura_mist(vec2(along * 4.0 - run * 1.6, COLOR.a * 9.0)) - 0.5) * 0.9;
	float twist = sin(along * 9.0 - run * 5.0) * 0.30;
	float first = exp(-pow((side - sway - twist) * 5.2, 2.0));
	float second = exp(-pow((side - sway + twist) * 5.2, 2.0));
	float torn = 0.45 + 0.85 * aura_mist(vec2(along * 9.0 - run * 3.2, side * 1.6 + 4.0));
	float veil = exp(-side * side * 4.5) * 0.30;
	float light = (first + second) * torn * 0.72 + veil * torn;
	// 큰 알갱이가 띄엄띄엄 달려간다
	float bead = fract(along * 2.2 - run * 0.9);
	light += exp(-pow((side - sway) * 4.0, 2.0) - pow((bead - 0.5) * 9.0, 2.0)) * 0.9;
	float ends = smoothstep(0.02, 0.20, along) * (1.0 - smoothstep(0.72, 1.0, along)) * (1.0 - smoothstep(0.75, 1.0, abs(side)));
	float force = COLOR.a * ends * (1.0 + surge);
	vec3 hot = mix(COLOR.rgb, vec3(1.0, 0.96, 0.86), smoothstep(0.75, 1.5, light) * 0.75);
	COLOR = vec4(hot * light * force, 1.0);
}
