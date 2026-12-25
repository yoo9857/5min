// 신의 축복 창이 열리는 순간: 하늘에서 빛기둥이 내려와 용사에게 닿고, 바닥에 고였다가 걷힌다 (radiance_dawn.gd). 더해지는 빛만 그린다
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform vec2 dawn_area = vec2(600.0, 630.0); // 무대의 크기 (px)
uniform vec2 dawn_foot = vec2(300.0, 440.0); // 빛이 닿는 바닥 (px)
uniform float dawn_fall = 0.0; // 빛의 머리가 내려온 몫 0 ~ 1
uniform float dawn_open = 0.0; // 닿은 뒤 기둥이 벌어진 몫 0 ~ 1
uniform float dawn_force = 0.0; // 기둥의 밝기
uniform float dawn_hit = 0.0; // 닿는 순간의 번쩍임

void fragment() {
	vec2 p = UV * dawn_area;
	float side = p.x - dawn_foot.x;
	float down = p.y / dawn_foot.y;
	float tip = dawn_fall * dawn_foot.y;
	float reached = 1.0 - smoothstep(tip - 26.0, tip + 14.0, p.y);
	float drop = p.y - dawn_foot.y;
	float floor_cut = 1.0 - smoothstep(-8.0, 26.0, drop);
	float wide = mix(9.0, 70.0, dawn_open) * (0.62 + 0.50 * down);
	// 가닥: 기둥 안에서 빛이 아래로 흐른다
	float strand = aura_mist(vec2(side * 0.085 / (0.7 + 0.5 * down) + 40.0, p.y * 0.006 - clock * 1.9));
	float fine = aura_mist(vec2(side * 0.23 / (0.7 + 0.5 * down) + 90.0, p.y * 0.011 - clock * 3.1));
	float column = exp(-side * side / (wide * wide)) * (0.42 + 0.75 * strand * strand + 0.30 * fine);
	float veil = exp(-side * side / (wide * wide * 7.5)) * 0.22 * (0.6 + 0.6 * strand);
	float pith = exp(-side * side / (wide * wide * 0.055)) * (1.0 - 0.72 * dawn_open);
	// 구름 사이로 새는 비스듬한 빛살
	float turn = side / (p.y + 210.0);
	float shaft = pow(aura_mist(vec2(turn * 13.0 + 20.0, clock * 0.35)), 2.4) * exp(-turn * turn * 9.0) * dawn_open * 0.55;
	float light = ((column + veil + pith) * reached + shaft * (1.0 - 0.45 * down)) * floor_cut * dawn_force;
	// 떨어지는 빛의 머리
	vec2 head = vec2(side, p.y - tip);
	light += exp(-dot(head, head) / 640.0) * 1.3 * dawn_force * (1.0 - dawn_open);
	// 바닥에 고이는 빛
	vec2 pool = vec2(side, drop * 3.1);
	float round = length(pool);
	light += exp(-round * round / (wide * wide * 4.4)) * dawn_open * dawn_force * (0.50 + 0.25 * strand);
	vec2 chest = vec2(side, drop + 96.0);
	float bloom = exp(-dot(chest, chest) / 9800.0) * dawn_hit;
	vec3 gold = mix(vec3(1.0, 0.60, 0.22), vec3(1.0, 0.93, 0.74), clamp(light * 0.85, 0.0, 1.0));
	COLOR = vec4(gold * light * 0.92 + vec3(1.0, 0.86, 0.58) * bloom, 0.0);
}
