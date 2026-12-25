shader_type spatial;
// 돌시계의 황금 바늘 (night_dial.gd): 층 넷이 한 메시다 (UV2.x: 0 꼬리빛 · 1 그림자 · 2 바늘 · 3 새 고리의 물결). 자리는 여기서 정한다:
// 바늘은 hand 만큼 돌고, 높이는 relief(땅 높이 그림)를 읽어 비탈에서도 땅에 붙는다
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D needle : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform vec4 gold : source_color = vec4(1.0, 0.80, 0.42, 1.0);
uniform float relief_half = 32.0;
uniform vec2 radius = vec2(11.5, 12.5);
uniform vec2 reach = vec2(0.335, 0.945);
uniform float needle_width = 1.5;
uniform float hand = 0.0;
uniform float heat = 0.0;
uniform float strike = 0.0;
uniform float calm = 1.0;
varying flat float layer;

const float TRAIL_TURN = 0.115;

vec2 seat(float turn, float share) {
	float a = turn * TAU - PI * 0.5;
	return vec2(cos(a), sin(a)) * radius * share;
}

void vertex() {
	layer = floor(UV2.x + 0.5);
	float lift = 0.05;
	vec2 at;
	if (layer < 0.5) {
		at = seat(hand - (1.0 - UV.y) * TRAIL_TURN, mix(reach.x, 1.09, UV.x));
	} else if (layer > 2.5) {
		// 물결: 숫자판에서 들판으로. 쉬는 동안은 한 점으로 접는다
		float run = 1.0 - strike;
		at = strike > 0.001 ? seat(UV.x, 1.0 + 1.35 * (1.0 - pow(1.0 - run, 2.2)) + VERTEX.z * (0.10 + 0.10 * run)) : vec2(0.0);
	} else {
		vec2 from = seat(hand, reach.x);
		vec2 to = seat(hand, reach.y);
		vec2 way = normalize(to - from);
		float width = needle_width * (layer > 1.5 ? 1.0 : 1.12);
		at = mix(from, to, UV.x) + vec2(-way.y, way.x) * VERTEX.z * width * 0.5;
		if (layer > 1.5) {
			lift = 0.30 + 0.05 * sin(TIME * 1.7);
		} else {
			at += vec2(0.16, 0.13);
		}
	}
	VERTEX = vec3(at.x, textureLod(relief, at / relief_half * 0.5 + 0.5, 0.0).r + lift, at.y);
}

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

void fragment() {
	vec3 warm = mix(LINEAR4(gold).rgb, vec3(1.0, 0.26, 0.05), 0.75 * heat);
	vec3 color = warm;
	float shape = 0.0;
	if (layer < 0.5) {
		// 꼬리빛: 바늘이 쓸고 온 자리에 남은 금가루
		// 바늘을 따라 동심원으로 길게 끌린 결이라 얼룩지지 않고 붓으로 쓸어 낸 듯하다
		float near = UV.y * UV.y;
		float streak = lattice(vec2(UV.x * 46.0, UV.y * 1.6 + 3.0)) * 0.6 + lattice(vec2(UV.x * 110.0, UV.y * 3.0 + 11.0)) * 0.4;
		float ends = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.88, UV.x);
		vec2 grid = vec2(UV.x * 34.0, UV.y * 15.0);
		vec2 id = floor(grid);
		float pick = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		vec2 off = fract(grid) - 0.5 - 0.5 * vec2(fract(pick * 17.0) - 0.5, fract(pick * 39.0) - 0.5);
		float mote = (1.0 - smoothstep(0.03, 0.16, length(off))) * step(0.72, pick) * near * (0.4 + 0.6 * sin(TIME * 3.0 + pick * 40.0));
		shape = (near * near * 0.17 + near * smoothstep(0.35, 0.85, streak) * 0.20 + max(mote, 0.0) * 0.8) * ends * (0.55 + 0.45 * UV.x);
		color = warm * (1.0 + 0.8 * max(mote, 0.0));
	} else if (layer > 2.5) {
		// 앞은 가늘고 또렷한 빛줄, 그 뒤로는 부드러운 여운과 시계 한가운데에서 뻗은 가는 빛살. 얼룩이 지지 않게 결은 둘레 방향으로만 바뀐다
		// (둘레의 칸 수는 256 의 배수라 한 바퀴의 이음매가 없다)
		float behind = 0.80 - UV.y;
		float wake = behind > 0.0 ? 1.0 - behind / 0.80 : 0.0;
		float front = exp(-abs(behind) * 46.0) + 0.30 * exp(-abs(behind) * 13.0);
		float ray = lattice(vec2(UV.x * 512.0, 7.0)) * 0.55 + lattice(vec2(UV.x * 1024.0, 19.0)) * 0.45;
		float reachy = lattice(vec2(UV.x * 256.0, 31.0));
		float rays = smoothstep(0.52, 0.86, ray) * smoothstep(0.55 - 0.5 * reachy, 1.0, wake);
		shape = (front * 0.72 + wake * wake * wake * 0.13 + rays * 0.30) * smoothstep(0.0, 0.35, strike) * smoothstep(1.0, 0.86, UV.y) * calm;
		color = LINEAR4(gold).rgb * 1.5 + 0.15;
	} else {
		vec4 metal = LINEAR4(texture(needle, vec2(UV.x, UV.y)));
		if (layer < 1.5) {
			color = vec3(0.010, 0.007, 0.020);
			shape = LINEAR4(textureLod(needle, UV, 3.0)).a * 0.62;
		} else {
			// 금속의 결을 따라 흐르는 빛 한 줄기와, 끝에 맺힌 불꽃
			float lum = dot(metal.rgb, vec3(0.3, 0.59, 0.11));
			float glint = exp(-abs(UV.x - fract(TIME * 0.27) * 1.6 + 0.3 + 0.15 * (UV.y - 0.5)) * 26.0);
			color = metal.rgb * (1.25 + 0.5 * UV.x) + warm * lum * (0.55 + 2.4 * glint) + warm * heat * lum * (0.9 + 0.5 * sin(TIME * 9.0));
			color += (LINEAR4(gold).rgb + 0.3) * lum * strike * strike * calm * 2.0;
			shape = metal.a;
		}
	}
	ALBEDO = color;
	ALPHA = clamp(shape, 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
