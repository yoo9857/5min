// 신의 축복 화면의 성소: 달빛이 드는 방과 바닥의 문양. 그림은 세로 한 폭이라 좌우로는 뒤집어 이어 붙인다 (늘리지 않는다).
// 축복이 오를수록 바닥의 청록 문양이 금빛으로 물들고, 용사의 불빛이 닿는 만큼 방이 밝아진다
shader_type canvas_item;
render_mode unshaded;
#include "res://game/entities/aura_light.gdshaderinc"

uniform sampler2D hall : filter_linear_mipmap, repeat_disable;
uniform vec2 hall_area = vec2(1800.0, 985.0); // 화면 (px)
uniform float hall_floor = 985.0; // 화면의 아래 끝 (px)
uniform vec4 hall_box = vec4(0.0, 0.0, 600.0, 1066.0); // 가운데 한 폭의 자리 (px)
uniform vec2 hall_altar = vec2(900.0, 780.0); // 발밑 (px)
uniform float hall_unit = 1.0; // 용사의 크기
uniform float hall_reach = 0.0; // 몸 오로라의 단계
uniform float hall_gild = 0.0; // 문양이 금빛으로 물든 만큼 (0 ~ 1)
uniform float hall_wake = 1.0; // 여는 연출의 어둠 0 ~ 1
uniform float hall_burst = 1.0; // 0 터진 순간 ~ 1 다 사라짐
uniform float hall_flash = 0.0;
uniform float hall_hush = 0.0; // 날개를 달았다: 등 뒤의 빛이 가라앉는다
uniform float hall_fire = 0.0; // 의식의 불이 방을 비추는 세기
uniform vec3 hall_tone = vec3(1.0, 0.6, 0.3); // 그 불의 색
uniform vec3 hall_shade = vec3(0.0, 0.0, 0.0); // 판이 놓이는 곳의 어둠: 왼쪽 끝 · 오른쪽 시작 · 아래 시작 (px)

void fragment() {
	vec2 p = UV * hall_area;
	float u = (p.x - hall_box.x) / hall_box.z;
	float v = clamp((p.y - hall_box.y) / hall_box.w, 0.0, 1.0);
	float turn = mod(u, 2.0);
	vec3 rock = texture(hall, vec2(turn > 1.0 ? 2.0 - turn : turn, v)).rgb;
	float side = max(0.0, abs(u - 0.5) - 0.5);
	float near = 1.0 - 0.60 * smoothstep(0.0, 1.0, side);
	vec3 scene = rock * vec3(0.66, 0.66, 0.80) * near * mix(0.42, 1.0, hall_wake);
	// 촛불은 스스로 탄다
	float wick = smoothstep(0.30, 0.66, rock.r - rock.b);
	if (wick > 0.0) {
		scene += rock * wick * near * (0.30 + 0.28 * aura_mist(vec2(clock * 4.0, floor(u * 6.0) + v * 3.0)));
	}
	// 바닥 문양: 청록 → 금빛. 가운데 폭의 것만 빛난다
	float rune = smoothstep(0.10, 0.32, min(rock.g, rock.b) - rock.r) * smoothstep(0.60, 0.66, v) * (1.0 - smoothstep(0.0, 0.25, side));
	vec2 off = p - hall_altar;
	float ring = length(vec2(off.x, off.y > 0.0 ? off.y * 1.9 : off.y * 0.92)) / hall_unit;
	float wave = 0.82 + 0.18 * sin(clock * 1.6 - ring * 0.018);
	vec3 gold = mix(aura_heat(0.62), vec3(1.0, 0.86, 0.52), 0.35) * dot(rock, vec3(0.30, 0.45, 0.25)) * vec3(1.26, 0.98, 0.72);
	float full = rune > 0.0 ? 1.0 - smoothstep(0.86, 1.0, ring / max(1.0, hall_gild * 470.0) + 0.10 * aura_mist(p * 0.02 + vec2(clock * 0.3, 0.0))) : 0.0;
	scene = mix(scene, mix(rock * 0.86, gold, full) * wave * mix(0.35, 1.0 + 0.25 * hall_gild, hall_wake), rune);
	// 하늘 창에서 내려오는 빛기둥
	float top = hall_box.y + hall_box.w * 0.075;
	float down = clamp((p.y - top) / max(1.0, hall_altar.y - top), 0.0, 1.0);
	float slim = abs(off.x) / (mix(0.17, 0.36, down) * hall_box.z);
	float shaft = pow(max(0.0, 1.0 - slim), 1.6) * smoothstep(0.0, 0.10, down) * (1.0 - smoothstep(0.80, 1.0, down) * 0.55) * step(p.y, hall_altar.y + 40.0);
	if (shaft > 0.0) {
		shaft *= 0.70 + 0.45 * aura_mist(vec2(off.x * 0.020, p.y * 0.006 - clock * 0.10));
	}
	scene += mix(vec3(0.38, 0.50, 0.92), vec3(1.0, 0.80, 0.46), hall_gild) * shaft * (0.20 + 0.10 * hall_gild) * hall_wake * (1.0 - 0.45 * hall_hush);
	// 용사의 불빛
	float far = ring / (170.0 + 120.0 * hall_reach);
	float light = 0.0;
	if (far < 1.1) {
		far /= 0.96 + 0.08 * aura_mist(p * 0.011 + vec2(clock * 0.45, -clock * 0.3));
		light = pow(max(0.0, 1.0 - far), 1.25) * aura_flicker() * min(1.0, hall_reach) * (1.0 + 0.7 * flare);
	}
	vec3 warm = aura_heat(0.52);
	scene += rock * mix(warm, vec3(1.0, 0.93, 0.82), 0.30) * light * (0.62 + 0.20 * hall_reach);
	scene += warm * light * light * (0.06 + 0.04 * hall_reach);
	// 의식의 불이 방을 비춘다: 가까운 기둥부터 물들고, 불을 바라보는 모서리가 밝다
	if (hall_fire > 0.002) {
		vec2 from = (off + vec2(0.0, 190.0 * hall_unit)) / hall_unit;
		float fall = 1.0 / (1.0 + dot(from, from) / (460.0 * 460.0));
		vec2 toward = -from / max(1.0, length(from)) * 3.5 * hall_unit / hall_box.zw * vec2(turn > 1.0 ? -1.0 : 1.0, 1.0);
		float facing = clamp((dot(rock, vec3(0.333)) - dot(texture(hall, vec2(turn > 1.0 ? 2.0 - turn : turn, v) + toward).rgb, vec3(0.333))) * 4.0, 0.0, 1.0);
		float glow = hall_fire * fall * aura_flicker();
		scene += rock * hall_tone * glow * (1.25 + 2.6 * facing) + hall_tone * hall_tone * glow * 0.07;
	}
	vec2 nape = (off + vec2(0.0, 132.0 * hall_unit)) / (vec2(220.0, 140.0) * hall_unit);
	scene *= 1.0 - hall_hush * (0.06 + 0.40 * exp(-dot(nape, nape)));
	// 발밑의 그림자
	vec2 sole = off / (vec2(58.0, 12.0) * hall_unit);
	scene *= 1.0 - 0.5 * exp(-dot(sole, sole) * 1.4);
	// 터지는 고리: 바닥을 훑고 지나간다
	float edge = ring - (1.0 - pow(1.0 - hall_burst, 2.6)) * 620.0;
	float band = 12.0 + hall_burst * 60.0;
	scene += (aura_heat(0.74) * 0.50 + rock * vec3(1.0, 0.78, 0.50) * 0.9) * exp(-edge * edge / (band * band)) * (1.0 - hall_burst) * step(hall_burst, 0.999);
	scene += (rock * vec3(1.9, 1.5, 0.9) + vec3(0.20, 0.11, 0.03)) * hall_flash * (1.0 - smoothstep(60.0, 460.0, ring));
	// 밝은 곳은 눌러 담는다: 하얗게 타면 바닥의 문양과 불의 색이 함께 사라진다
	float peak = max(scene.r, max(scene.g, scene.b));
	scene *= peak > 0.58 ? (0.58 + 0.34 * (1.0 - exp(-(peak - 0.58) * 1.7))) / peak : 1.0;
	// 판과 카드가 놓이는 곳은 가라앉힌다
	float veil = 0.62 * (1.0 - smoothstep(hall_shade.x * 0.55, hall_shade.x * 1.15, p.x)) * step(1.0, hall_shade.x);
	veil = max(veil, 0.72 * smoothstep(hall_shade.y - 130.0, hall_shade.y + 40.0, p.x) * step(1.0, hall_shade.y));
	veil = max(veil, 0.80 * smoothstep(hall_shade.z - 60.0, hall_shade.z + 130.0, p.y) * step(1.0, hall_shade.z));
	veil = max(veil, 0.55 * (1.0 - smoothstep(20.0, 130.0, p.y)));
	veil = max(veil, 0.50 * smoothstep(hall_floor - 150.0, hall_floor, p.y));
	scene = mix(scene, vec3(0.024, 0.026, 0.070), veil);
	COLOR = vec4(min(scene, vec3(1.0)), 1.0);
}
