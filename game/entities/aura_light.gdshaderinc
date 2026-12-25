// 오로라 (Aura) · 무기 빛: 전투(3D)와 로비(2D)가 같은 식을 쓴다. 길이의 단위 = 용사의 키.
// 용사 = 스스로 빛나는 등불: 몸 둘레의 잔불 · 떠오르는 불티 (aura_fire) + 땅에 번지는 불빛 (aura_pool)
// 이 파일을 쓰는 셰이더의 값 이름은 아래 식 안의 변수 이름과 겹치지 않게 한다 (겹치면 식이 그 값을 읽는다) → 무기 쪽은 blade_ 로 시작
// 무기 = 날에서 번져 나와 위로 흩어지는 빛 (aura_blade). 번짐은 미리 흐려 둔 그림(WeaponHalo)에서 읽어 결이 남지 않는다
uniform float grade = 1.0; // 용사의 단계 1 ~ 3
uniform float clock = 0.0;
uniform float flare = 0.0; // 공격 · 스킬 · 오르는 순간
uniform float show = 1.0;
uniform float gain = 1.0; // 전투는 화면 빛 번짐이 더해지므로 로비보다 낮춘다
uniform vec3 blade_fist = vec3(0.0); // 쥔 손의 자리 (무기 위) · 반지름: 손은 하얗게 타지 않는다
uniform float lean = 0.0; // 달릴 때 뒤로 눕는 만큼

float aura_rand(float n) {
	return fract(sin(n * 12.9898 + 4.137) * 43758.5453);
}

// 칸마다의 난수. sin 을 쓰면 그래픽 칩의 반올림이 칸마다 달라 이음매가 보인다
float aura_cell(vec2 slot) {
	vec3 p = fract(vec3(slot.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float aura_mist(vec2 p) {
	vec2 slot = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(aura_cell(slot), aura_cell(slot + vec2(1.0, 0.0)), f.x), mix(aura_cell(slot + vec2(0.0, 1.0)), aura_cell(slot + vec2(1.0, 1.0)), f.x), f.y);
}

// 불의 색: 0 = 스러지는 끝, 1 = 심지. 단계 = 불씨 · 황금 불꽃 · 용의 불
vec3 aura_heat(float h) {
	vec3 edge = grade < 1.5 ? vec3(0.62, 0.17, 0.04) : grade < 2.5 ? vec3(0.80, 0.32, 0.05) : vec3(0.88, 0.20, 0.07);
	vec3 body = grade < 1.5 ? vec3(1.00, 0.50, 0.16) : grade < 2.5 ? vec3(1.00, 0.68, 0.22) : vec3(1.00, 0.46, 0.14);
	vec3 core = grade < 1.5 ? vec3(1.00, 0.84, 0.54) : grade < 2.5 ? vec3(1.00, 0.95, 0.70) : vec3(1.00, 0.93, 0.74);
	return mix(mix(edge, body, smoothstep(0.0, 0.5, h)), core, smoothstep(0.5, 1.0, h));
}

// 촛불처럼 고르지 않게 흔들리는 밝기
float aura_flicker() {
	return 0.86 + 0.10 * aura_mist(vec2(clock * 3.1, 3.0)) + 0.08 * aura_mist(vec2(clock * 8.7, 9.0));
}

// 땅에 번지는 불빛. p = 발밑에서 잰 거리 (reach = 빛이 닿는 끝)
vec4 aura_pool(vec2 p, float reach) {
	float far = length(p) / (reach * (0.95 + 0.10 * aura_mist(p * 1.7 + vec2(clock * 0.5, -clock * 0.37))));
	float fall = pow(max(0.0, 1.0 - far), 1.45) / (1.0 + 1.6 * far * far);
	float dance = 0.80 + 0.20 * aura_mist(p * 3.2 - vec2(clock * 0.9, clock * 0.6));
	float power = fall * dance * aura_flicker() * gain * show * (0.44 + 0.07 * grade) * (1.0 + 0.48 * flare);
	return vec4(aura_heat(min(0.18 + fall * 0.42, 0.55)) * power, 0.0);
}

// 몸 둘레의 잔불과 불티. q = 발밑이 (0, 0) · 위가 +y
vec4 aura_fire(vec2 q) {
	float y = max(q.y, 0.0);
	float x = q.x - lean * y * y;
	// 두 겹의 번짐: 몸 곁의 짙은 빛 + 용사 키만큼 둘레로 둥글게 퍼지는 넓은 빛 (단계가 오를수록 멀리)
	vec2 heart = vec2(x / (0.42 + 0.05 * grade), (q.y - 0.44) / (0.58 + 0.06 * grade));
	vec2 sky = vec2(x / (0.74 + 0.15 * grade), (q.y - 0.50) / (0.74 + 0.14 * grade));
	float haze = aura_mist(vec2(x * 1.6 + 0.4 * sin(clock * 0.6), y * 1.5 - clock * 0.55));
	float halo = exp(-dot(heart, heart) * 2.1) * (0.18 + 0.03 * grade) + exp(-dot(sky, sky) * 1.7) * (0.20 + 0.055 * grade) * (0.72 + 0.56 * haze);
	// 몸을 감싸 오르는 불길: 위로 갈수록 모이고 끝이 풀린다. 결을 세로로만 늘이면 기둥처럼 선다
	float narrow = (0.38 + 0.05 * grade) * (1.0 - 0.52 * smoothstep(0.25, 1.45, y));
	float far = length(vec2(x / narrow, (q.y - 0.42) / (0.60 + 0.12 * grade)));
	vec2 curl = vec2(haze - 0.5, 0.0) * 0.45;
	float tongue = aura_mist(vec2(x * 5.2, y * 3.1 - clock * 1.9) + curl) * 0.60 + aura_mist(vec2(x * 11.5, y * 6.6 - clock * 3.3) + curl * 2.0) * 0.40;
	float lick = smoothstep(0.34, 1.10, tongue + 0.66 - far * 0.74) * (1.0 - smoothstep(0.42, 1.30, far));
	lick *= (0.20 + 0.13 * grade) * (0.55 + 0.75 * aura_mist(vec2(x * 8.0 + tongue, y * 2.6 - clock * 1.7)));
	float heat = clamp(halo * 0.9 + lick * 0.9, 0.0, 0.72);
	vec3 sum = aura_heat(heat) * (halo * aura_flicker() + lick);
	// 불티: 저마다 다른 때에 떠올라 흔들리며 식는다
	int count = 4 + 5 * int(grade + 0.5);
	for (int i = 0; i < 19; i++) {
		if (i >= count) {
			break;
		}
		float own = aura_rand(float(i) + 0.5);
		float life = fract(clock * (0.26 + 0.20 * own) + own * 7.0);
		vec2 at = vec2((aura_rand(float(i) * 3.1) - 0.5) * (1.1 + 0.22 * grade) + 0.075 * sin(clock * (1.6 + own) + own * 30.0) - lean * 1.1 * life, -0.02 + life * (0.90 + 0.72 * own));
		float gap = length(q - at);
		float glow = exp(-gap * gap * 5000.0) * 1.5 + exp(-gap * gap * 700.0) * 0.26;
		sum += aura_heat(1.0 - life * 0.8) * glow * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.55, 1.0, life)) * (0.65 + 0.35 * sin(clock * 11.0 + own * 50.0));
	}
	float edge = (1.0 - smoothstep(0.86, 1.34, abs(q.x))) * (1.0 - smoothstep(1.42, 1.94, q.y)) * smoothstep(-0.19, -0.03, q.y);
	float power = gain * show * edge * (1.0 + 0.52 * flare);
	return vec4(sum * power, min(halo * 0.30 + lick * 0.62, 0.62) * show * edge);
}

// 무기의 빛. at = 흐린 그림 안의 자리 (0 ~ 1), q = 무기 위의 자리 (용사 키), up = 무기에서 본 하늘 쪽, ink = 무기 그림의 진하기
// blur = (가까운 · 중간 · 넓은 번짐), power = 강화의 세기 0 ~ 1
vec4 aura_blade(sampler2D halo, vec2 at, vec2 q, vec2 scale, vec2 up, float ink, vec3 tone, float power) {
	float pale = smoothstep(0.45, 0.92, min(tone.r, min(tone.g, tone.b)));
	tone = pow(tone, vec3(1.7 + 2.6 * pale)) * (1.0 - 0.34 * pale); // 옅은 색은 더해지면 희게 뜬다 → 제 색을 짙게
	float drift = aura_mist(q * 9.0 - up * clock * 0.55);
	float curl = aura_mist(q * 21.0 - up * clock * 1.25 + 7.0);
	vec2 warp = (vec2(drift, curl) - 0.5) * (0.030 + 0.045 * power);
	vec3 still = texture(halo, at + warp * 0.35 * scale).rgb;
	// 위로 흘러 흩어지는 빛: 아래쪽 번짐을 끌어 올려 읽는다
	float low = texture(halo, at + (warp * 1.5 - up * 0.045) * scale).g;
	float high = texture(halo, at + (warp * 2.6 - up * 0.105) * scale).b;
	// 결은 밝기만 출렁이게 하고 끊지는 않는다: 0 까지 내려가면 번짐이 고리처럼 찢긴다
	float wisp = low * mix(0.38, 1.0, smoothstep(0.15, 1.0, drift * 0.6 + curl * 0.4)) * 0.80 + high * mix(0.30, 1.0, smoothstep(0.20, 1.05, drift)) * 0.70;
	float breath = 0.90 + 0.10 * sin(clock * 2.1);
	float body = (still.r * 0.16 + still.g * 0.44 + still.b * 0.74) * breath;
	float outside = 1.0 - ink * 0.62;
	float light = (body * outside + wisp * (0.35 + 0.65 * power)) * (0.30 + 0.78 * power);
	// 날을 타고 천천히 지나가는 윤
	float slide = fract(clock * 0.17) * 2.4 - 0.7;
	float sheen = exp(-pow((q.x + q.y) - slide, 2.0) * 90.0) * ink * (0.25 + 0.55 * power);
	vec3 hue = mix(tone, vec3(1.0), clamp(still.r * 0.30 * power, 0.0, 0.5));
	vec3 sum = hue * light + mix(tone, vec3(1.0), 0.6) * (sheen * 0.8 + ink * 0.05 * power * breath);
	vec2 wrist = q - blade_fist.xy;
	wrist -= up * clamp(dot(wrist, up), 0.0, 0.17); // 손에서 피어오르는 자락까지
	float cool = blade_fist.z > 0.0 ? 1.0 - 0.90 * exp(-dot(wrist, wrist) / (blade_fist.z * blade_fist.z)) : 1.0;
	return vec4(sum * gain * show * (1.0 + 0.7 * flare), min(still.g * 0.30 + wisp * 0.12, 0.4) * power * show) * cool;
}
