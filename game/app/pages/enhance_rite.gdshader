// 무기 강화 의식의 무대 (enhance_rite.gd, 용사는 enhance_hall): 화면을 어둠으로 누르고, 그 어둠 속에서 힘이 모였다가 터진다. 알파 = 어둠, 색 = 더해지는 빛.
// 길이의 단위 = 무기 그림의 반지름 (rite_unit px)
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

uniform vec2 rite_ratio = vec2(720.0, 1280.0);
uniform vec2 rite_heart = vec2(360.0, 540.0);
uniform float rite_unit = 200.0;
uniform vec3 rite_tone = vec3(1.0);
uniform float rite_dim = 0.0;
uniform float rite_heat = 0.0; // 모인 힘 0 ~ 1
uniform float rite_fire = 0.0; // 1 = 용의 불 (+11 부터)
uniform float rite_beat = 0.0; // 내리친 순간 1 → 0
uniform float rite_since = 9.0; // 터진 뒤 지난 초 (아직이면 큰 값)
uniform float rite_glare = 1.0;
uniform float rite_force = 1.0; // 단계가 높을수록 거세다

vec3 rite_hue(float h) {
	vec3 own = mix(rite_tone * vec3(0.42, 0.34, 0.50), mix(rite_tone, vec3(1.0, 0.98, 0.94), smoothstep(0.55, 1.0, h) * 0.85), smoothstep(0.0, 0.55, h));
	return mix(own, aura_heat(h), rite_fire);
}

// 밖에서 안으로 빨려 드는 빛줄기 한 겹
float rite_streak(float r, float turn, float lanes, float seed) {
	float slot = turn * lanes;
	float own = aura_rand(floor(slot) + seed);
	float off = (fract(slot) - 0.5 - (aura_rand(floor(slot) * 3.1 + seed) - 0.5) * 0.6) * r * 6.2832 / lanes * rite_unit;
	float run = fract(r * 0.62 + clock * (1.5 + 1.3 * own) + own * 7.0);
	float body = smoothstep(0.0, 0.05, run) * pow(1.0 - run, 2.6);
	return exp(-off * off / (1.2 + 3.4 * own)) * body * step(0.42, own);
}

void fragment() {
	vec2 p = (UV * rite_ratio - rite_heart) / rite_unit;
	float r = length(p);
	vec2 way = p / max(r, 0.001);
	float turn = atan(p.y, p.x) / 6.2832 + 0.5;
	float up = -p.y;
	vec3 sum = vec3(0.0);
	// 무기를 감싸는 열기
	float halo = exp(-r * r * 1.25) * 0.34 + exp(-r * 1.7) * 0.22;
	sum += rite_hue(0.30 + 0.35 * rite_heat) * halo * (0.30 + 1.05 * rite_heat + 1.1 * rite_beat) * aura_flicker();
	// 뒤에서 타오르는 불길
	float base = up + 1.02;
	float sway = 0.12 * sin(base * 3.1 - clock * 3.0) * base;
	float tongue = aura_mist(vec2((p.x + sway) * 3.4, base * 1.9 - clock * 2.9)) * 0.60 + aura_mist(vec2((p.x - sway) * 7.6, base * 3.9 - clock * 5.2)) * 0.40;
	float width = (0.92 + 0.22 * rite_fire) * (0.55 + 0.45 * rite_heat);
	float hull = 1.0 - abs(p.x + sway) / max(0.08, width * (1.0 - 0.26 * base));
	float tall = 1.15 + 1.5 * rite_heat + 0.5 * rite_fire * rite_heat;
	float fire = smoothstep(0.42, 1.18, tongue + hull * 0.80 - base / tall * 0.62) * smoothstep(-0.10, 0.16, base) * step(0.0, hull);
	fire *= rite_heat;
	sum += rite_hue(clamp(fire * 0.92, 0.0, 0.86)) * fire * (0.85 + 0.45 * rite_fire);
	// 빨려 드는 빛
	float pull = rite_streak(r, turn, 64.0, 11.0) + rite_streak(r, turn, 38.0, 47.0) * 1.5;
	sum += rite_hue(0.78) * pull * smoothstep(0.50, 1.0, r) * (1.0 - smoothstep(1.9, 3.8, r)) * rite_heat * 1.25;
	// 바닥에 고이는 빛
	vec2 g = (p - vec2(0.0, 1.10)) / vec2(1.65, 0.26);
	sum += rite_hue(0.46) * exp(-dot(g, g) * 1.2) * (0.16 + 0.62 * rite_heat + 0.8 * rite_beat) * aura_flicker();
	// 터짐: 빛살 · 훑고 지나가는 고리 둘 · 섬광
	float b = rite_since;
	if (b < 3.0) {
		float shaft = pow(aura_mist(way * 3.3 + vec2(b * 0.22, 5.0)), 2.6) * 1.7 + pow(aura_mist(way * 8.5 - vec2(3.0, b * 0.30)), 4.0) * 1.5;
		sum += rite_hue(0.70) * shaft * exp(-r * 0.52) * smoothstep(0.1, 0.7, r) * exp(-b * 1.55) * 1.25 * rite_glare;
		float torn = 0.045 * (aura_mist(way * 9.0 + b) - 0.5);
		float first = (r * (1.0 + torn) - 4.4 * (1.0 - exp(-b * 3.0))) / (0.04 + 0.26 * b);
		float second = (r * (1.0 - torn) - 2.7 * (1.0 - exp(-b * 2.4))) / (0.04 + 0.20 * b);
		sum += rite_hue(0.86) * (exp(-first * first) * (0.55 + 0.75 * aura_mist(way * 7.0 - b * 2.0)) + exp(-second * second) * 0.45) * exp(-b * 3.1) * rite_glare;
		sum += mix(rite_hue(0.95), vec3(1.0), 0.6) * (exp(-r * r * (0.9 + 9.0 * b)) * 1.15 + 0.16 * exp(-b * 18.0)) * exp(-b * 8.0) * rite_glare;
		sum += rite_hue(0.52) * exp(-r * r * 0.60) * exp(-b * 1.5) * 0.42;
	}
	sum *= rite_force;
	float dark = rite_dim * (0.86 + 0.09 * smoothstep(0.5, 2.8, r) + 0.11);
	vec3 room = sum * rite_dim + vec3(0.020, 0.022, 0.050) * dark;
	COLOR = vec4(room, dark);
}
