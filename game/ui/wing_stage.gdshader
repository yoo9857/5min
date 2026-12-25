// 「날개」 창의 무대: 밤하늘에 날개에서 번지는 빛살 · 별 · 바닥의 빛. 처음 받는 순간에는 빛이 등으로 모였다가 (gather) 고리로 터진다 (burst)
shader_type canvas_item;

uniform vec2 ratio = vec2(626.0, 430.0); // 무대의 크기 (px)
uniform vec2 heart = vec2(313.0, 200.0); // 날개뼈 자리 (px)
uniform vec4 night = vec4(0.04, 0.07, 0.19, 1.0);
uniform vec4 dusk = vec4(0.16, 0.14, 0.31, 1.0);
uniform vec4 gold = vec4(1.0, 0.77, 0.23, 1.0);
uniform vec4 core = vec4(1.0, 0.96, 0.81, 1.0);
uniform float clock = 0.0;
uniform float shine = 1.0; // 빛살의 세기 (날개가 없을 때 0)
uniform float gather = -1.0; // 0 ~ 1 = 빛이 모이는 중, 그 밖에는 없음
uniform float burst = 1.0; // 0 터진 순간 ~ 1 다 사라짐
uniform float flash = 0.0;

const int SPARKS = 22;

float rand(float n) {
	return fract(sin(n * 78.233 + 1.7) * 43758.5453);
}

void fragment() {
	vec2 p = UV * ratio;
	vec2 off = p - heart;
	float far = length(off);
	float angle = atan(off.y, off.x);
	vec3 sky = mix(night.rgb, dusk.rgb, UV.y * UV.y);
	// 별
	vec2 slot = floor(p / 34.0);
	float seed = rand(slot.x * 7.0 + slot.y * 131.0);
	vec2 star = (slot + 0.2 + 0.6 * vec2(rand(seed * 91.0), rand(seed * 37.0))) * 34.0;
	float near_star = length(p - star);
	sky += core.rgb * step(0.62, seed) * exp(-near_star * near_star * 0.55) * (0.35 + 0.35 * sin(clock * (0.6 + seed) + seed * 40.0)) * (1.0 - UV.y * 0.8);
	// 천천히 도는 빛살과 둘레의 빛
	float rays = sin(angle * 9.0 + clock * 0.22) * sin(angle * 5.0 - clock * 0.15) * 0.5 + 0.5;
	rays *= 0.6 + 0.4 * sin(angle * 23.0 - clock * 0.31);
	float glow = exp(-far * far / 26000.0);
	sky += gold.rgb * (rays * rays * exp(-far / 210.0) * 0.55 + glow * 0.30) * shine;
	// 바닥
	vec2 floor_at = (p - vec2(heart.x, ratio.y - 42.0)) / vec2(205.0, 40.0);
	float ground = dot(floor_at, floor_at);
	sky += mix(gold.rgb, core.rgb, 0.2) * (exp(-ground * 1.6) * 0.42 + exp(-pow(ground - 1.0, 2.0) * 60.0) * 0.16) * max(shine, 0.12);
	// 모이는 빛: 사방에서 날아와 등에 스며든다
	if (gather >= 0.0 && gather < 1.0) {
		for (int i = 0; i < SPARKS; i++) {
			float own = rand(float(i) + 3.0);
			float life = clamp((gather - own * 0.45) / 0.55, 0.0, 1.0);
			float way = rand(float(i) * 5.0) * 6.2832 + life * 1.4;
			vec2 at = heart + vec2(cos(way), sin(way)) * mix(300.0, 6.0, life * life * (3.0 - 2.0 * life));
			float gap = length(p - at);
			sky += mix(gold.rgb, core.rgb, life) * (exp(-gap * gap / 14.0) + exp(-gap / 13.0) * 0.30) * smoothstep(0.0, 0.15, life) * step(life, 0.999);
		}
		sky += core.rgb * exp(-far * far / mix(30.0, 1500.0, gather * gather)) * gather;
	}
	// 터지는 고리
	float ring = far - (1.0 - pow(1.0 - burst, 2.5)) * 460.0;
	float width = 10.0 + burst * 46.0;
	sky += mix(core.rgb, gold.rgb, burst) * exp(-ring * ring / (width * width)) * (1.0 - burst) * 0.9;
	sky = mix(sky, core.rgb, flash);
	COLOR = vec4(min(sky, vec3(1.0)), 1.0);
}
