// 타격 축복 (Aura.STRIKE): 맞은 자리에서 터지는 신성한 불꽃. 전투(strike_bless.gdshader)와 신의 축복 창(ui/strike_bless_2d.gdshader)이 같은 식을 쓴다.
// 1단계 = 백금빛 불꽃과 십자 섬광, 2단계 = 바닥에 번지는 빛의 고리, 3단계 = 하늘에서 내리꽂히는 빛줄기
// p = 판 안의 자리 (-1 ~ 1, 위가 +y), bless_age 0 ~ 1, bless_side = 때린 쪽 (-1 ~ 1), bless_rank = 단계, bless_heavy = 마무리 일격 0 · 1
#include "res://game/entities/aura_light.gdshaderinc"

const float BLESS_SEAT = -0.42; // 맞은 자리의 높이 (판의 아래쪽: 불꽃은 위로 오른다)

vec4 bless_strike(vec2 p, float bless_age, float bless_side, float bless_seed, float bless_rank, float bless_heavy) {
	vec2 d = p - vec2(0.0, BLESS_SEAT);
	float run = bless_age * (2.0 - bless_age);
	float left = 1.0 - bless_age;
	vec3 ivory = vec3(1.0, 0.965, 0.82);
	vec3 gold = vec3(1.0, 0.76, 0.25);
	vec3 amber = vec3(0.94, 0.40, 0.05);
	// 불꽃: 아래가 둥글고 위로 뾰족하게 갈라져 오른다
	vec2 q = d - vec2(bless_side * 0.12, 0.20) * run;
	q.x *= 1.0 + 1.1 * clamp(q.y, 0.0, 1.0);
	q.y *= q.y > 0.0 ? 0.60 : 1.35;
	float torn = aura_mist(q * vec2(4.6, 3.0) + vec2(bless_seed * 31.0, -bless_age * 4.2)) * 0.48 + aura_mist(q * vec2(10.5, 6.4) + vec2(bless_seed * 17.0, -bless_age * 7.0)) * 0.34 + aura_mist(q * 19.0 + vec2(bless_seed * 7.0, -bless_age * 10.0)) * 0.18;
	float wide = (0.36 + 0.055 * bless_rank + 0.10 * bless_heavy) * (0.50 + 0.70 * run);
	float f = 1.0 - length(q) / wide + (torn - 0.5) * 2.0 - bless_age * bless_age * 1.7;
	f -= (1.0 - smoothstep(0.02, 0.42 * run + 0.03, length(d))) * smoothstep(0.16, 0.50, bless_age) * 1.1;
	float fire = smoothstep(0.0, 0.34, f);
	float heat = clamp(f * 1.35 - bless_age * 0.45, 0.0, 1.0);
	vec3 sum = mix(mix(amber, gold, smoothstep(0.02, 0.36, heat)), ivory, smoothstep(0.46, 1.0, heat)) * fire;
	// 십자 섬광: 세로로 길다
	float hit = exp(-bless_age * bless_age * 34.0);
	float tall = 6.4 - 1.3 * bless_rank;
	float flash = exp(-abs(d.x) * 30.0 - d.y * d.y * tall) * 1.25 + exp(-abs(d.y) * 38.0 - d.x * d.x * 9.0) * 0.95 + exp(-dot(d, d) * 30.0) * 0.9;
	sum += ivory * flash * hit * (0.85 + 0.35 * bless_heavy);
	// 빛의 고리: 바닥에 눕는다
	float ringed = step(1.5, bless_rank);
	vec2 g = vec2(d.x, (d.y + 0.07) * 2.7);
	float around = atan(g.y, g.x);
	float gap = (length(g) - run * (0.58 + 0.07 * bless_rank + 0.12 * bless_heavy)) / (0.030 + 0.045 * bless_age);
	float ring = exp(-gap * gap) * left * sqrt(left) * ringed * (0.62 + 0.38 * sin(around * 12.0 + bless_seed * 6.0));
	sum += mix(gold, ivory, 0.45) * ring * 1.05;
	// 하늘에서 내리꽂히는 빛줄기
	float shafted = step(2.5, bless_rank + bless_heavy * 0.6);
	float thin = 0.050 + 0.075 * run;
	float strand = aura_mist(vec2(d.x * 34.0 + bless_seed * 9.0, d.y * 2.2 + bless_age * 7.0));
	float fall = smoothstep(1.15 - bless_age * 9.0, 0.95 - bless_age * 9.0, d.y * -1.0 + 1.0) + step(0.10, bless_age);
	float shaft = exp(-d.x * d.x / (thin * thin)) * smoothstep(-0.05, 0.05, d.y) * (1.0 - smoothstep(0.95, 1.40, d.y)) * left * left * (0.60 + 0.75 * strand) * min(1.0, fall);
	sum += mix(gold, ivory, 0.62) * shaft * shafted * (0.95 + 0.35 * bless_heavy);
	// 떠오르는 빛가루
	int count = 5 + 2 * int(bless_rank + 0.5);
	for (int i = 0; i < 11; i++) {
		if (i >= count) {
			break;
		}
		float own = aura_rand(float(i) + bless_seed * 57.0);
		float two = aura_rand(float(i) * 3.7 + bless_seed * 23.0);
		vec2 at = vec2((own - 0.5) * 1.55 + bless_side * 0.30, 0.16 + 1.05 * two) * run * 0.92 + vec2(0.05 * sin(bless_age * 9.0 + own * 20.0), 0.0);
		vec2 off = d - at;
		float close = length(off);
		float star = exp(-abs(off.x) * 90.0 - off.y * off.y * 900.0) + exp(-abs(off.y) * 90.0 - off.x * off.x * 900.0);
		sum += mix(gold, ivory, 0.5) * (exp(-close * close * 3200.0) * 1.7 + star * 0.55) * smoothstep(0.0, 0.10, bless_age) * (1.0 - smoothstep(0.45 + 0.4 * own, 1.0, bless_age));
	}
	float edge = (1.0 - smoothstep(0.80, 1.0, abs(p.x))) * (1.0 - smoothstep(0.84, 1.0, abs(p.y)));
	return vec4(sum, min(0.94, fire * 0.90 + ring * 0.30 + shaft * shafted * 0.34)) * edge;
}
