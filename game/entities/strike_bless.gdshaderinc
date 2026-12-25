// 타격 축복 (Aura.STRIKE): 맞은 자리에서 터지는 신성한 불꽃과 땅에 새겨지는 문장. 전투(strike_bless · strike_seal)와 신의 축복 창(ui/strike_*_2d)이 같은 식을 쓴다.
// 1단계 = 백금빛 불꽃과 십자 섬광, 2단계 = 땅에 새겨졌다 타 없어지는 황금 십자 문장, 3단계 = 하늘에서 내리꽂히는 빛줄기 (마무리 일격은 빛기둥)
// bless_age 0 ~ 1, bless_side = 때린 쪽 (-1 ~ 1), bless_rank = 단계, bless_heavy = 마무리 일격 0 · 1
#include "res://game/entities/aura_light.gdshaderinc"

const float BLESS_SEAT = -0.42; // 맞은 자리의 높이 (판의 아래쪽: 불꽃은 위로 오른다)

// p = 판 안의 자리 (x -1 ~ 1, y -1 ~ bless_top, 위가 +y)
vec4 bless_strike(vec2 p, float bless_top, float bless_age, float bless_side, float bless_seed, float bless_rank, float bless_heavy) {
	vec2 d = p - vec2(0.0, BLESS_SEAT);
	float run = bless_age * (2.0 - bless_age);
	float left = 1.0 - bless_age;
	vec3 ivory = vec3(1.0, 0.955, 0.80);
	vec3 gold = vec3(1.0, 0.77, 0.25);
	vec3 amber = vec3(0.92, 0.42, 0.05);
	// 불꽃: 아래가 둥글고 위로 뾰족하게 갈라져 오른다
	vec2 q = d - vec2(bless_side * 0.12, 0.20) * run;
	q.x *= 1.0 + 1.1 * clamp(q.y, 0.0, 1.0);
	q.y *= q.y > 0.0 ? 0.58 : 1.35;
	float torn = aura_mist(q * vec2(4.6, 3.0) + vec2(bless_seed * 31.0, -bless_age * 4.2)) * 0.48 + aura_mist(q * vec2(10.5, 6.4) + vec2(bless_seed * 17.0, -bless_age * 7.0)) * 0.34 + aura_mist(q * 19.0 + vec2(bless_seed * 7.0, -bless_age * 10.0)) * 0.18;
	float wide = (0.42 + 0.05 * bless_rank + 0.08 * bless_heavy) * (0.55 + 0.65 * run);
	float f = 1.0 - length(q) / wide + (torn - 0.5) * 2.0 - bless_age * bless_age * 1.7;
	f -= (1.0 - smoothstep(0.02, 0.42 * run + 0.03, length(d))) * smoothstep(0.16, 0.50, bless_age) * 1.1;
	float fire = smoothstep(0.0, 0.30, f);
	float heat = clamp(f * 1.35 - bless_age * 0.45, 0.0, 1.0);
	vec3 sum = mix(mix(amber, gold, smoothstep(0.0, 0.26, heat)), ivory, smoothstep(0.48, 1.0, heat)) * fire;
	float cover = fire * 0.94;
	// 불꽃 둘레의 짧은 그늘: 밝은 풀밭과 눈밭에서도 빛이 도드라진다
	vec2 dim = (d - vec2(0.0, 0.16)) * vec2(1.75, 1.45);
	float shade = exp(-dot(dim, dim) * 2.2) * smoothstep(0.0, 0.08, bless_age) * left * (0.34 + 0.05 * bless_rank);
	cover = max(cover, shade);
	// 십자 섬광: 세로로 길다
	float hit = exp(-bless_age * bless_age * 60.0);
	float tall = 5.4 - 1.2 * bless_rank;
	float flash = exp(-abs(d.x) * 26.0 - d.y * d.y * tall) * 1.25 + exp(-abs(d.y) * 32.0 - d.x * d.x * 6.0) * 1.05 + exp(-dot(d, d) * 26.0) * 0.9;
	sum += ivory * flash * hit * (0.90 + 0.35 * bless_heavy);
	// 하늘에서 내리꽂히는 빛줄기: 마무리 일격은 굵은 기둥이 되어 더 오래 선다
	float shafted = step(2.5, bless_rank + bless_heavy * 0.6);
	float pillar = shafted * bless_heavy * step(2.5, bless_rank);
	float thin = mix(0.055 + 0.060 * run, 0.17 + 0.05 * run, pillar) * mix(1.0, sqrt(max(left, 0.0)), pillar);
	float strand = aura_mist(vec2(d.x * mix(34.0, 16.0, pillar) + bless_seed * 9.0, d.y * 1.6 + bless_age * 9.0));
	float reach = bless_top - BLESS_SEAT;
	float fell = smoothstep(0.0, 0.14, d.y - abs(d.x) * 3.2 - reach * (1.0 - bless_age / 0.09));
	float column = smoothstep(-0.07, 0.03, d.y + 0.05 * d.x * d.x * 20.0) * (1.0 - smoothstep(reach * 0.55, reach * 0.98, d.y)) * fell;
	float body = exp(-pow(abs(d.x) / max(thin, 0.001), mix(2.0, 3.2, pillar)));
	float core = exp(-d.x * d.x / max(thin * thin * 0.16, 0.0001));
	float shaft = column * shafted * mix(left * left, smoothstep(0.0, 0.45, left), pillar);
	vec3 warm = vec3(1.0, 0.74, 0.34);
	sum += (warm * body * (0.45 + 0.85 * strand) + vec3(1.0, 0.93, 0.78) * core * 0.9) * shaft * mix(0.85, 1.05, pillar);
	cover = max(cover, body * shaft * mix(0.40, 0.72, pillar));
	// 기둥이 땅을 때린 자리에서 부챗살로 퍼지는 빛
	float way = atan(d.x, max(d.y, 0.001) + 0.05);
	float ray = pow(0.5 + 0.5 * cos(way * 17.0 + bless_seed * 40.0), 9.0) * exp(-length(d) * 2.3) * smoothstep(-0.02, 0.10, d.y) * smoothstep(0.05, 0.16, bless_age) * left * left;
	sum += mix(gold, ivory, 0.4) * ray * (0.75 * pillar + 0.30 * shafted);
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
		float star = exp(-abs(off.x) * 80.0 - off.y * off.y * 700.0) + exp(-abs(off.y) * 80.0 - off.x * off.x * 700.0);
		sum += mix(gold, ivory, 0.5) * (exp(-close * close * 2400.0) * 1.7 + star * 0.65) * smoothstep(0.0, 0.10, bless_age) * (1.0 - smoothstep(0.45 + 0.4 * own, 1.0, bless_age));
	}
	float edge = (1.0 - smoothstep(0.80, 1.0, abs(p.x))) * (1.0 - smoothstep(0.84, 1.0, -p.y)) * (1.0 - smoothstep(bless_top - 0.16, bless_top, p.y));
	return vec4(sum, min(0.95, cover)) * edge;
}

// 땅에 새겨지는 황금 십자 문장. p = 땅 위의 자리 (-1 ~ 1), 가운데 = 맞은 자리의 발밑
vec4 bless_seal(vec2 p, float bless_age, float bless_seed, float bless_heavy) {
	float grow = 1.0 - pow(1.0 - min(1.0, bless_age / 0.14), 3.0);
	vec2 q = p / max(0.25 + 0.75 * grow, 0.05);
	float r = length(q);
	float around = atan(q.y, q.x);
	float ring = exp(-pow((r - 0.74) / 0.030, 2.0)) + 0.65 * exp(-pow((r - 0.61) / 0.014, 2.0));
	float notch = smoothstep(0.70, 0.95, cos(around * 16.0)) * smoothstep(0.62, 0.64, r) * (1.0 - smoothstep(0.69, 0.71, r)) * 0.45;
	// 네 갈래 십자는 고리를 뚫고 나온다 (한쪽 면은 밝고 한쪽 면은 짙어 새긴 것처럼 보인다)
	vec2 m = abs(q);
	float cusp = sqrt(m.x) * 1.10 + sqrt(m.y) * 1.10;
	float star = 1.0 - smoothstep(1.02, 1.07, cusp);
	float line = exp(-pow((cusp - 1.045) / 0.032, 2.0)) * (1.0 - smoothstep(0.90, 0.97, r));
	float facet = 0.62 + 0.38 * step(0.0, (m.x - m.y) * q.x * q.y);
	vec2 n = abs(vec2(q.x + q.y, q.y - q.x) * 0.70711);
	float small = 1.0 - smoothstep(0.70, 0.76, sqrt(n.x) + sqrt(n.y));
	float mark = min(1.0, max(max(ring, notch), max(max(star * facet, line), small * 0.60)));
	// 가운데부터 타서 사라진다
	float torn = aura_mist(q * 5.0 + bless_seed * 13.0) * 0.6 + aura_mist(q * 13.0 - bless_seed * 7.0) * 0.4;
	float keep = smoothstep(-0.10, 0.14, torn + 0.30 * r - bless_age * bless_age * 1.45);
	float heat = exp(-bless_age * 9.0);
	vec3 tone = mix(vec3(1.0, 0.66, 0.15), vec3(1.0, 0.92, 0.66), heat);
	float inside = 1.0 - smoothstep(0.70, 0.98, r);
	float wash = exp(-r * r * 2.6) * heat;
	vec3 sum = tone * (mark * keep * (1.0 + 0.40 * heat) + wash * (0.55 + 0.25 * bless_heavy));
	float cover = max(mark * keep * 0.90, inside * 0.46 * (1.0 - smoothstep(0.55, 1.0, bless_age)));
	return vec4(sum, cover) * (1.0 - smoothstep(0.94, 1.0, length(p))) * smoothstep(0.0, 0.03, bless_age);
}
