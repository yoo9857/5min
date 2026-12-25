shader_type spatial;
// 틈 아래의 땅 (night_rift.gd): 금이 뻗고, 남은 시간이 고리로 줄어들고, 닫힐 때 충격파가 번진다. UV 는 가운데가 0 인 자리(1 = 판의 폭).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float crack = 0.0;
uniform float left = 0.0;
uniform float heat = 0.0;
uniform float wave = 0.0;
uniform float glow = 1.0;
uniform float seed = 0.0;

// 큰 수를 곱하는 난수(sin × 43758)는 소수 오차까지 키워 이웃 마디의 값이 어긋난다 (가장자리가 가로로 끊김). 오차에 둔한 식을 쓴다
float hash(float n) {
	float h = fract((n + seed) * 0.1031 + 0.137);
	h *= h + 33.33;
	return fract(h * (h + h));
}

void fragment() {
	vec2 p = UV * 2.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float a = atan(p.x, -p.y);
	float turn = fract(a / TAU + 1.0);
	vec3 tone = LINEAR4(hue).rgb;
	// 열세 갈래의 금: 마디마다 꺾이며 바깥으로 갈수록 가늘다
	float lines = 13.0;
	float s = a / TAU * lines;
	float light = 0.0;
	for (int i = 0; i < 2; i++) {
		float id = mod(floor(s) + float(i), lines);
		float reach = crack * (0.34 + 0.44 * hash(id));
		float knot = r * 9.0;
		float bend = mix(hash(id * 7.0 + floor(knot)), hash(id * 7.0 + floor(knot) + 1.0), fract(knot)) - 0.5;
		float off = (fract(s) - float(i)) - (hash(id + 31.0) - 0.5) * 0.7 - bend * 0.55;
		float wide = off / lines * TAU * r;
		float taper = smoothstep(reach, reach * 0.2, r);
		light += (exp(-abs(wide) * 95.0) + 0.24 * exp(-abs(wide) * 17.0)) * taper;
	}
	float pool = exp(-r * r * 15.0) * crack;
	// 남은 시간: 위에서 시작해 시계 방향으로 지워진다. 끝에는 달아오른 심지
	float ring = exp(-abs(r - 0.66) * 74.0);
	float lit = step(1.0 - left, turn) * step(0.001, left);
	float fuse = exp(-abs(turn - (1.0 - left)) * 90.0) * step(0.001, left);
	float ticks = smoothstep(0.42, 0.5, abs(fract(turn * 12.0) - 0.5)) * exp(-abs(r - 0.70) * 60.0);
	float dial = ring * (lit * (0.9 + heat * 0.5 * sin(TIME * 13.0)) + fuse * 2.2) + ticks * lit * 0.5;
	dial += 0.10 * exp(-abs(r - 0.66) * 30.0) * step(0.001, left);
	float shock = wave * exp(-abs(r - (1.0 - wave) * 0.97) * 22.0);
	vec3 urgent = mix(tone, vec3(1.0, 0.24, 0.10), heat * 0.75);
	ALBEDO = tone * (light * 1.25 + pool * 0.9) + vec3(0.55) * light * light + urgent * dial * 1.35 + (tone + 0.45) * shock * 1.6;
	float dark = smoothstep(0.62, 0.0, r) * 0.42 * crack;
	ALPHA = clamp(max(dark, light * 0.9 + pool * 0.5 + dial * 0.92 + shock), 0.0, 1.0) * glow * smoothstep(1.0, 0.94, r);
	ALBEDO = TO_SCREEN(ALBEDO);
}
