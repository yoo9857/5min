// 「신의 축복」을 올리는 의식의 빛 (radiance_rite.gd 가 순서를 정하고 여기서는 그리기만 한다): 방의 어둠 · 바닥에 고인 빛 · 하늘 창의 빛줄기 · 빛기둥 · 터지는 순간.
// 불은 radiance_blaze 가 따로 세운다. 길이의 단위 = 용사의 키, 발밑이 (0, 0) · 위가 +y
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://game/entities/aura_light.gdshaderinc"

const float FIRE_TILT = 0.30; // 바닥을 비스듬히 내려다본 만큼

uniform vec2 rite_area = vec2(720.0, 1280.0); // 이 판의 크기 (px)
uniform vec2 rite_foot = vec2(360.0, 540.0); // 용사의 발밑 (px)
uniform float rite_unit = 280.0; // 용사의 키 (px)
uniform vec2 rite_mark = vec2(0.0); // 빛이 내리꽂히는 자리 (발밑에서, 키의 배수)
uniform float rite_way = 1.0; // 1 = 방의 어둠과 바닥의 빛 (용보다도 뒤), -1 = 용사의 앞
uniform float rite_holy = 0.0; // 타격 축복 = 1
uniform vec3 rite_tone = vec3(0.95, 0.5, 0.2); // 바닥에 번지는 빛의 색 (더할수록 노랗게 뜨지 않게 불보다 짙다)
uniform float rite_dim = 0.0; // 방의 어둠
uniform float rite_pool = 0.0; // 바닥에 고인 빛
uniform float rite_flash = 0.0; // 터지는 순간
uniform vec2 rite_wave = vec2(0.0); // 바닥을 훑고 간 불의 물결: 반지름 · 세기
uniform vec3 rite_beams = vec3(0.0); // 하늘 창의 빛줄기: 모인 몫 · 세기 · 하늘 창의 높이
uniform vec3 rite_column = vec3(0.0); // 내리꽂히는 빛기둥: 폭 · 세기 · 머리가 내려온 높이

vec3 fire_tone(float h, float fire_holy) {
	vec3 gold = mix(mix(vec3(0.86, 0.38, 0.05), vec3(1.0, 0.76, 0.27), smoothstep(0.0, 0.40, h)), vec3(1.0, 0.96, 0.82), smoothstep(0.45, 1.0, h));
	return mix(aura_heat(h), gold, fire_holy);
}

vec4 sky_beams(vec2 p) {
	float top = rite_beams.z;
	float light = 0.0;
	for (int i = 0; i < 6; i++) {
		float own = float(i) - 2.5;
		float sway = sin(clock * (0.9 + 0.23 * float(i)) + float(i) * 2.1);
		float land = rite_mark.x + (own * 0.92 + 0.75 * sway) * (1.0 - rite_beams.x);
		float down = clamp((top - p.y) / (top - rite_mark.y), 0.0, 1.02);
		float gap = abs(p.x - mix(rite_mark.x * 0.4, land, down));
		float wide = mix(0.035, 0.17, down);
		light += exp(-gap * gap / (wide * wide)) * smoothstep(0.0, 0.10, down) * smoothstep(1.02, 0.97, down) * (0.55 + 0.45 * sway * sway);
		vec2 seat = (p - vec2(land, rite_mark.y)) / vec2(0.24, 0.24 * FIRE_TILT);
		light += exp(-dot(seat, seat)) * 0.75;
	}
	light *= 0.62 + 0.55 * aura_mist(vec2(p.x * 5.0, p.y * 1.2 + clock * 0.5));
	return vec4(mix(vec3(1.0, 0.80, 0.42), vec3(1.0, 0.97, 0.86), clamp(light * 0.5, 0.0, 1.0)) * light / (1.0 + 0.55 * light) * rite_beams.y * 0.62, 0.0);
}

vec4 sky_column(vec2 p) {
	vec2 d = p - rite_mark;
	float wide = rite_column.x;
	float strand = aura_mist(vec2(d.x * 9.0 / (0.4 + wide), d.y * 0.9 + clock * 7.0)) * 0.6 + aura_mist(vec2(d.x * 26.0 / (0.4 + wide), d.y * 2.0 + clock * 12.0)) * 0.4;
	float skirt = wide * (1.0 + 0.55 * exp(-max(d.y, 0.0) * 3.2));
	float stand = smoothstep(-0.16, 0.03, d.y + d.x * d.x * 0.30 / max(wide, 0.05)) * smoothstep(rite_column.z - 0.02, rite_column.z + 0.35, d.y + abs(d.x) * -1.5);
	skirt *= 0.80 + 0.45 * strand;
	float body = exp(-pow(abs(d.x) / skirt, 2.0)) * (0.50 + 0.60 * strand);
	float core = exp(-d.x * d.x / (skirt * skirt * 0.13)) * (0.42 + 0.66 * strand);
	float veil = exp(-abs(d.x) / (skirt * 2.4)) * 0.26;
	vec3 sum = mix(vec3(1.0, 0.66, 0.20), vec3(1.0, 0.97, 0.86), clamp(core * 1.05, 0.0, 1.0)) * min(body * 1.15, 1.0) + vec3(1.0, 0.70, 0.28) * veil;
	return vec4(sum, min(0.94, body)) * stand * rite_column.y;
}

void fragment() {
	vec2 px = UV * rite_area;
	vec2 p = vec2(px.x - rite_foot.x, rite_foot.y - px.y) / rite_unit;
	vec4 all = vec4(0.0);
	if (rite_way > 0.0) {
		vec2 far = (p - vec2(0.0, 0.35)) / vec2(2.7, 1.9);
		all = vec4(vec3(0.010, 0.007, 0.024), 1.0) * rite_dim * clamp(0.80 + 0.26 * dot(far, far), 0.0, 1.0);
		vec2 seat = (p - rite_mark * rite_holy) / vec2(1.55, 1.55 * FIRE_TILT);
		float glow = exp(-dot(seat, seat) * 1.5) * rite_pool * aura_flicker();
		all.rgb += rite_tone * glow;
		// 물결이 지나간 바닥은 달아올라 있다
		if (rite_wave.y > 0.002) {
			vec2 trod = (p - rite_mark * rite_holy) / vec2(1.0, FIRE_TILT);
			float past = rite_wave.x - length(trod);
			float grain = aura_mist(trod * 3.2) * 0.6 + aura_mist(trod * 8.0 + 7.3) * 0.4;
			// 불의 밑동 바깥까지 빛이 번진다: 딱 끊으면 밑동과 바닥 사이에 검은 선이 생긴다
			past += (grain - 0.5) * 0.9;
			float reach = smoothstep(-0.85, 0.10, past);
			// 막 지나간 곳은 환하게 달아오르고, 식으면서 숯불의 결만 남는다
			float fresh = exp(-max(past, 0.0) * 2.4);
			float ember = exp(-max(past, 0.0) * 0.9) * smoothstep(0.42, 0.72, grain);
			all.rgb += (mix(rite_tone, vec3(1.0, 0.86, 0.60), 0.30 * fresh) * fresh * 0.72 + rite_tone * ember * 0.30) * reach * rite_wave.y * (0.62 - 0.16 * rite_holy) / (0.7 + 0.45 * rite_wave.x);
		}
		if (rite_beams.y > 0.002) {
			all += sky_beams(p);
		}
	} else {
		if (rite_column.y > 0.002) {
			all = sky_column(p);
		}
		vec2 d = p - mix(vec2(0.0, 0.45), rite_mark + vec2(0.0, 0.18), rite_holy);
		// 터지는 순간: 하얀 덩어리가 아니라 길게 뻗는 빛의 십자
		float cross_light = exp(-abs(d.x) * 15.0 - d.y * d.y * 1.1) + exp(-abs(d.y) * 19.0 - d.x * d.x * 0.55) + exp(-dot(d, d) * 7.0) * 0.8;
		all.rgb += mix(fire_tone(0.85, rite_holy), vec3(1.0, 0.98, 0.92), 0.4) * (cross_light + 0.06) * rite_flash;
	}
	COLOR = all;
}
