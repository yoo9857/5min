// 오로라 (Aura): 전투(3D)와 로비(2D)가 같은 식을 쓴다. 길이의 단위 = 용사의 키, q = 발밑이 (0, 0) · 위가 +y
uniform float grade = 1.0; // 단계 1 ~ 3: 빛 자락이 늘고 높아지며 색이 더해진다
uniform float clock = 0.0;
uniform float flare = 0.0; // 공격 · 스킬의 순간
uniform float show = 1.0;
uniform float gain = 1.0; // 전투는 화면 빛 번짐이 더해지므로 로비보다 낮춘다
uniform float lean = 0.0; // 달릴 때 뒤로 눕는 만큼

const vec3 AURA_TEAL = vec3(0.16, 1.00, 0.68);
const vec3 AURA_SKY = vec3(0.20, 0.58, 1.00);
const vec3 AURA_VIOLET = vec3(0.70, 0.30, 1.00);
const vec3 AURA_ROSE = vec3(1.00, 0.38, 0.66);
const vec3 AURA_GOLD = vec3(1.00, 0.80, 0.32);

float aura_rand(float n) {
	return fract(sin(n * 12.9898 + 4.137) * 43758.5453);
}

// 아래(0)에서 위(1)로 물드는 색
vec3 aura_hue(float h) {
	vec3 one = mix(AURA_TEAL, AURA_SKY, h);
	vec3 two = mix(mix(AURA_TEAL, AURA_SKY, smoothstep(0.0, 0.5, h)), AURA_VIOLET, smoothstep(0.4, 0.9, h));
	vec3 three = mix(mix(mix(AURA_GOLD, AURA_TEAL, smoothstep(0.02, 0.28, h)), AURA_VIOLET, smoothstep(0.34, 0.68, h)), AURA_ROSE, smoothstep(0.72, 1.0, h));
	return grade < 1.5 ? one : grade < 2.5 ? two : three;
}

// 천천히 떠오르는 빛 알갱이. scale = 칸 수
float aura_motes(vec2 q, float scale, float rate) {
	vec2 p = q * scale - vec2(0.0, clock * rate);
	vec2 slot = floor(p);
	float seed = aura_rand(slot.x * 7.0 + slot.y * 31.0);
	vec2 at = vec2(0.25 + 0.5 * aura_rand(seed * 91.0), 0.25 + 0.5 * aura_rand(seed * 37.0));
	float far = length(p - slot - at);
	return step(0.66, seed) * (exp(-far * far * 420.0) * 0.9 + exp(-far * far * 46.0) * 0.26) * (0.6 + 0.4 * sin(clock * 3.0 + seed * 40.0));
}

// 용사 뒤에 선 빛의 장막 + 발밑의 고리 (곱해 둔 투명도)
vec4 aura_veil(vec2 q) {
	float rise = 0.74 + 0.19 * grade + 0.16 * flare;
	float spread = 0.29 + 0.045 * grade;
	int count = 3 + 2 * int(grade + 0.5);
	float y = max(q.y, 0.0) / rise;
	vec3 sum = vec3(0.0);
	float body = 0.0;
	for (int i = 0; i < 9; i++) {
		if (i >= count) {
			break;
		}
		float own = aura_rand(float(i));
		float middle = mix(-spread, spread, (float(i) + 0.5) / float(count)) * (1.0 + 0.30 * y);
		float sway = sin(q.y * 4.2 - clock * (0.8 + own * 0.5) + own * 6.28) * 0.045 * (0.4 + y * 1.4) + sin(q.y * 9.0 - clock * 1.7 + own * 20.0) * 0.014;
		float x = q.x - middle - sway - lean * y * y;
		float d = x / (mix(0.040, 0.070, own) * (1.0 - 0.35 * y));
		// 장막의 접힌 쪽은 또렷하고 반대쪽은 번진다
		float fold = exp(-d * d * (d > 0.0 ? 1.7 : 0.42));
		float top = 0.80 + 0.20 * sin(clock * (0.5 + own * 0.6) + own * 17.0);
		float reach = smoothstep(-0.02, 0.10, q.y) * (1.0 - smoothstep(top * 0.30, top, y));
		float threads = 0.70 + 0.30 * sin(x * 118.0 + own * 40.0 + sin(q.y * 6.0 - clock) * 1.5);
		float lit = fold * reach * threads * (0.50 + 0.50 * own);
		sum += aura_hue(clamp(y * 0.95 + (own - 0.5) * 0.22, 0.0, 1.0)) * lit;
		body += lit;
	}
	float ground = length(q / vec2(0.36 + 0.03 * grade, 0.088));
	// 땅에 번진 빛: 가운데는 옅고, 도는 물결 같은 가는 고리
	float round_at = atan(q.y / 0.088, q.x / 0.4);
	float flow = 0.62 + 0.38 * sin(round_at * 3.0 - clock * 1.6) * sin(round_at * 5.0 + clock * 0.9);
	float ring = exp(-pow((ground - 0.96) * (ground > 0.96 ? 5.0 : 8.0), 2.0)) * (0.10 + 0.11 * grade) * flow + exp(-ground * ground * 2.2) * (0.05 + 0.05 * grade);
	sum += aura_hue(0.05) * ring;
	float motes = grade < 1.5 ? 0.0 : aura_motes(q, 8.0, 0.9) + (grade < 2.5 ? 0.0 : aura_motes(q + vec2(0.31, 0.0), 6.0, 1.5));
	float room = (1.0 - smoothstep(0.24, 0.62, abs(q.x))) * smoothstep(0.02, 0.2, q.y) * (1.0 - smoothstep(0.55, 1.0, y));
	sum += mix(aura_hue(clamp(y, 0.0, 1.0)), vec3(1.0), 0.35) * motes * room;
	float edge = 1.0 - smoothstep(0.56, 0.74, abs(q.x));
	float power = gain * show * edge * (0.78 + 0.10 * grade) * (1.0 + 0.55 * flare);
	// 밝은 잔디 · 눈 위에서도 색이 보이게 뒤를 조금 어둡힌다
	return vec4(sum * power, min(body * 0.42 + ring * 0.25, 0.55) * show * edge);
}

float aura_ink(sampler2D sheet, vec4 cell, vec2 at) {
	vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
	return texture(sheet, cell.xy + at * cell.zw).a * inside.x * inside.y;
}

// 무기를 감싼 빛. at = 무기 그림 안의 자리 (0 ~ 1, 밖은 넘친다), per = 용사 키 1 이 그림에서 얼마인가
vec4 aura_edge(sampler2D sheet, vec4 cell, vec2 at, vec2 per) {
	float ink = aura_ink(sheet, cell, at);
	float near = 0.0;
	float wide = 0.0;
	float reach = 0.016 + 0.006 * grade + 0.008 * flare;
	vec2 q = at / per;
	for (int i = 0; i < 8; i++) {
		float way = float(i) * 0.7853982 + 0.3;
		vec2 dir = vec2(cos(way), sin(way)) * per;
		near += aura_ink(sheet, cell, at + dir * reach * 0.55);
		wide += aura_ink(sheet, cell, at + dir * reach * (1.45 + 0.35 * sin(q.x * 34.0 + q.y * 27.0 - clock * 3.4)));
	}
	near *= 0.125;
	wide *= 0.125;
	float flow = 0.5 + 0.5 * sin((q.x - q.y) * 9.0 - clock * 1.5);
	float wave = 0.72 + 0.28 * sin((q.x + q.y) * 21.0 - clock * 3.1);
	float halo = (near * 0.95 + wide * 0.75) * (1.0 - ink * 0.86);
	vec3 hue = aura_hue(flow);
	vec3 sum = hue * halo * wave * (0.72 + 0.20 * grade) + mix(hue, vec3(1.0), 0.6) * near * (1.0 - ink) * 0.35;
	if (grade > 1.5) {
		sum += mix(hue, vec3(1.0), 0.35) * aura_motes(q, 15.0, 1.6) * smoothstep(0.02, 0.2, wide) * (grade - 1.0) * 0.8;
	}
	return vec4(sum * gain * show * (1.0 + 0.6 * flare), halo * 0.38 * show);
}
