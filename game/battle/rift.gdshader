shader_type spatial;
// 시공의 틈 (night_rift.gd): 허공이 세로로 찢기고 그 너머로 다른 시대의 풍경(rift_worlds.png 의 한 칸)이 비친다.
// spread 0 = 실금, 1 = 활짝. heat = 닫힐 때가 다가올수록 1. burst = 열리고 닫히는 순간의 빛. 카메라를 보는 세로 판이고 바닥에 발을 둔다.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D worlds : source_color, filter_linear_mipmap, repeat_disable;
uniform float view = 0.0;
uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float spread = 0.0;
uniform float heat = 0.0;
uniform float burst = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
// 카메라 쪽으로 당기는 거리: 소품 · 용사 · 몬스터와 같아야 밑동 자리대로 가려진다 (prop_billboard.gdshaderinc)
uniform float pull = 0.0;
varying vec2 look;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	base.xyz -= normalize(base.xyz) * pull;
	look = (INV_VIEW_MATRIX[3].xz - MODEL_MATRIX[3].xz) * 0.03;
	POSITION = PROJECTION_MATRIX * (base + vec4(VERTEX.xy, 0.0, 0.0));
}

// 큰 수를 곱하는 난수(sin × 43758)는 소수 오차까지 키워 이웃 마디의 값이 어긋난다 (가장자리가 가로로 끊김). 오차에 둔한 식을 쓴다
float hash(float n) {
	float h = fract((n + seed) * 0.1031 + 0.137);
	h *= h + 33.33;
	return fract(h * (h + h));
}

// 꺾인 선: 마디마다 다른 쪽으로 기울어 종이처럼 찢긴다
float tear(float y, float knots, float salt) {
	float k = y * knots;
	return mix(hash(floor(k) + salt), hash(floor(k) + 1.0 + salt), fract(k)) - 0.5;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float tall = p.y * 1.09;
	float body = max(0.0, 1.0 - tall * tall);
	float tremble = 0.012 * heat * sin(TIME * 31.0 + p.y * 9.0);
	float mid = tear(p.y, 3.0, 3.0) * 0.17 + tear(p.y, 8.0, 17.0) * 0.06 + tremble;
	float half_w = pow(body, 0.72) * (0.018 + 0.47 * spread);
	float left = half_w * (1.0 + 0.62 * tear(p.y, 6.0, 41.0)) + tear(p.y, 15.0, 5.0) * 0.05 * spread * body;
	float right = half_w * (1.0 + 0.62 * tear(p.y, 7.0, 67.0)) + tear(p.y, 13.0, 9.0) * 0.05 * spread * body;
	float x = p.x - mid;
	float d = x < 0.0 ? -x - left : x - right;
	float end = smoothstep(1.0, 0.86, abs(tall));
	// 너머의 풍경: 보는 자리에 따라 조금 밀려 깊이가 생기고, 가장자리로 갈수록 그 시대의 빛에 잠긴다
	vec2 at = vec2(0.5 + x * 0.42, 0.5 + p.y * 0.40) + look * vec2(-0.55, 0.12) + 0.006 * vec2(sin(TIME * 0.7 + p.y * 5.0), cos(TIME * 0.6 + p.x * 6.0));
	at = clamp(at, vec2(0.02), vec2(0.98));
	vec3 scene = LINEAR4(textureLod(worlds, vec2((view + at.x) * 0.2, at.y), 0.6)).rgb;
	vec3 glow = LINEAR4(hue).rgb;
	float depth = clamp(-d / max(0.02, half_w), 0.0, 1.0);
	scene = mix(scene, dot(scene, vec3(0.3, 0.6, 0.1)) * glow * 1.9, 0.42);
	scene *= 0.46 + 0.86 * depth;
	float haze = 0.5 + 0.5 * sin(at.y * 9.0 - TIME * 0.8 + sin(at.x * 7.0 + TIME * 0.5) * 1.4);
	scene += glow * (0.10 * haze + 0.46 * pow(1.0 - depth, 3.0));
	scene = mix(scene, vec3(1.0) + glow, burst * 0.85);
	float inside = smoothstep(0.012, -0.006, d) * end;
	// 찢긴 가장자리: 흰 심지와 번지는 빛, 시간이 다할수록 떤다
	float beat = 1.0 + heat * 0.5 * sin(TIME * 13.0);
	float core = exp(-abs(d) * 95.0) * end;
	float bloom = exp(-abs(d) * 13.0) * end;
	float air = exp(-max(d, 0.0) * 4.6) * end * (0.10 + 0.24 * spread + 0.5 * burst);
	// 곁으로 뻗은 잔금
	float branch = 0.0;
	for (int i = 0; i < 4; i++) {
		float n = float(i);
		float y0 = mix(-0.62, 0.66, (n + 0.5) / 4.0) + (hash(n + 90.0) - 0.5) * 0.2;
		float side = mod(n, 2.0) < 0.5 ? 1.0 : -1.0;
		float run = x * side - half_w * 0.7;
		float reach = (0.16 + 0.24 * hash(n + 51.0)) * (0.35 + 0.65 * spread + 0.4 * burst);
		float line = abs(p.y - y0 - run * (hash(n + 7.0) - 0.62) * 1.7 - tear(run * 3.0, 4.0, n * 13.0) * 0.09);
		branch += exp(-line * 120.0) * step(0.0, run) * smoothstep(reach, 0.0, run);
	}
	// 틈 둘레를 떠도는 시간의 조각: 저마다 너머의 풍경을 비춘다
	float shard = 0.0;
	vec3 mirror = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float n = float(i);
		float turn = TIME * (0.22 + 0.16 * hash(n + 3.0)) + n * 1.257;
		vec2 c = vec2(cos(turn) * (0.44 + 0.22 * hash(n + 11.0)), sin(turn * 0.8 + n) * 0.66);
		c *= 0.32 + 0.68 * spread;
		vec2 q = p - c;
		float spin = TIME * (0.6 + hash(n)) + n * 2.0;
		q = vec2(q.x * cos(spin) - q.y * sin(spin), q.x * sin(spin) + q.y * cos(spin));
		float size = (0.030 + 0.034 * hash(n + 23.0)) * spread;
		float cut = abs(q.x) * (1.25 + 0.7 * sign(q.y + 0.01)) + abs(q.y) * 0.72 - size;
		float face = smoothstep(0.008, -0.004, cut);
		mirror = mix(mirror, mix(glow, vec3(1.0), 0.35 + 0.35 * sin(spin * 1.7)) * 1.15, face);
		shard = max(shard, face);
	}
	shard *= 1.0 - inside;
	vec3 rim = glow * (bloom * 1.5 * beat + air * 1.4 + branch * 1.3) + vec3(1.0) * (core * 1.7 + branch * 0.6);
	ALBEDO = mix(rim, scene + rim * 0.55, inside);
	ALBEDO = mix(ALBEDO, mirror, shard);
	ALPHA = clamp(max(max(inside, shard), max(core, bloom * 0.72) + air + branch * 0.9), 0.0, 1.0) * fade;
	ALBEDO = TO_SCREEN(ALBEDO);
}
