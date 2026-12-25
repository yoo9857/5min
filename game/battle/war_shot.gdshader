shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#include "res://core/screen_color.gdshaderinc"
// 날아오는 돌의 꼬리 (war_shots.gd): 띠의 마디마다 지나온 포물선의 자리를 다시 계산해 곡선을 따라 휜다. 앞은 돌을 감싼 불, 뒤는 풀리는 연기.
// 돌이 땅에 닿은 뒤(flight > 1)에도 꼬리는 마저 따라 들어온다

uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform vec3 from;
uniform vec3 to;
uniform float apex = 9.0;
uniform float flight = -1.0;
uniform float width = 1.6;
const float TAIL = 0.32;

vec3 arc(float t) {
	return mix(from, to, t) + vec3(0.0, apex * 4.0 * t * (1.0 - t), 0.0);
}

void vertex() {
	float t = clamp(flight - UV.y * TAIL + 0.026, 0.0, 1.0);
	vec3 here = (VIEW_MATRIX * vec4(arc(t), 1.0)).xyz;
	vec3 there = (VIEW_MATRIX * vec4(arc(t + 0.012), 1.0)).xyz;
	vec2 way = normalize(there.xy - here.xy + vec2(1e-5));
	here.xy += vec2(-way.y, way.x) * (UV.x - 0.5) * width * mix(1.0, 1.55, UV.y);
	here *= 1.0 - 0.55 / max(1.0, -here.z);
	POSITION = flight < 0.0 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * vec4(here, 1.0);
}

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float back = UV.y;
	// 연기는 지나온 자리에 멈춰 있다: 무늬를 띠가 아니라 포물선 위의 자리에 매단다
	float place = (flight - back * TAIL) * 34.0;
	float curl = lattice(vec2(place, x * 1.6 + 7.0)) * 0.6 + lattice(vec2(place * 2.7, x * 3.4)) * 0.4;
	float alive = step(back * TAIL, flight) * (1.0 - smoothstep(1.0, 1.34, flight));
	float puff = smoothstep(0.0, 0.34, curl * 0.95 + 0.10 - abs(x) * mix(0.75, 0.62, back));
	float smoke = puff * 0.58 * smoothstep(0.04, 0.20, back) * (1.0 - smoothstep(0.35, 1.0, back)) * alive;
	vec3 color = mix(vec3(0.018, 0.015, 0.028), vec3(0.070, 0.057, 0.076), smoothstep(-0.3, 0.7, curl - x * 0.5)) * smoke;
	color += vec3(0.50, 0.13, 0.02) * smoke * (1.0 - smoothstep(0.05, 0.34, back));
	// 돌을 감싸고 뒤로 찢어지는 불 (돌이 닿으면 꺼진다). 전쟁터의 다른 불처럼 붉은 테 · 주황 · 노랑 · 흰 속으로 나뉜다
	vec2 rush = vec2(x * 2.2 + 11.0, back * 17.0 - flight * 52.0);
	float lick = lattice(rush) * 0.62 + lattice(rush * vec2(2.1, 2.3) + 5.0) * 0.38;
	float sway = (lattice(vec2(back * 9.0 - flight * 30.0, 3.0)) - 0.5) * 0.55 * smoothstep(0.08, 0.5, back);
	float girth = 0.92 * sqrt(clamp(back / 0.075, 0.0, 1.0)) * (1.0 - smoothstep(0.08, 0.58, back)) * mix(0.90 + 0.2 * lick, 0.10 + 1.75 * lick, smoothstep(0.06, 0.40, back));
	float body = girth - abs(x + sway);
	float flame = smoothstep(0.0, 0.07, body) * step(flight, 1.0);
	vec3 fire = mix(vec3(0.34, 0.022, 0.003), vec3(0.82, 0.115, 0.006), smoothstep(0.08, 0.15, body));
	fire = mix(fire, vec3(1.15, 0.33, 0.022), smoothstep(0.28, 0.40, body + 0.30 * (lick - 0.5)));
	fire = mix(fire, vec3(1.45, 0.76, 0.15), smoothstep(0.50, 0.64, body + 0.42 * (lick - 0.5)) * (1.0 - smoothstep(0.10, 0.30, back)));
	color = mix(color, fire, flame * 0.94);
	ALBEDO = color;
	ALPHA = clamp(max(smoke, flame * 0.80), 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
