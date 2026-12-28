shader_type spatial;
// 틈에서 불어 나오는 그 시대의 숨 (night_rift.gd): 눈 · 안개 · 불티 · 잎 · 금빛 먼지 · 재가 구멍에서 전장으로 쏟아진다.
// 갈라지는 동안 · 닫히는 순간(gather)에는 거꾸로 틈으로 빨려 드는 빛줄기가 된다. 닫히고 나면(send) 흩어진 빛이 모두 home(용사의 자리)으로 날아간다.
// UV = 알갱이의 모서리(0 ~ 1), COLOR = 난수 넷. soft 0 = 또렷한 조각, 1 = 번지는 연기. lift = 위(+) · 아래(-)로 흐르는 힘, shine = 빛나는 몫
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float size = 0.16;
uniform float soft = 0.0;
uniform float lift = -0.5;
uniform float shine = 0.5;
uniform float long = 1.0;
uniform float blow = 0.0;
uniform float gather = 0.0;
uniform float send = 0.0;
uniform vec3 home = vec3(0.0);
uniform float pull = 0.0;
varying float seen;
varying float pale;
varying float spark;

// 용사에게 날아가는 빛의 자리. part = 온 길의 몫
vec3 flight(vec4 r, float part) {
	vec3 birth = vec3((r.z - 0.5) * 0.9, 1.6 + 3.0 * r.w, 0.2);
	vec3 bow = vec3((r.x - 0.5) * 8.0, (r.z - 0.2) * 4.0, (r.w - 0.5) * 3.0) * sin(part * 3.1416);
	return mix(birth, home, part * part) + bow * (1.0 - part);
}

void vertex() {
	vec4 r = COLOR;
	float t = fract(TIME * (0.30 + 0.22 * r.x) + r.y * 7.0);
	float age = mix(t, 1.0 - t, step(0.5, gather));
	vec3 from = vec3((r.z - 0.5) * 1.9, mix(0.7 + 5.4 * r.w, 0.2 + 1.5 * r.w, soft), 0.25);
	vec3 way = vec3((r.z - 0.5) * 7.5, (r.w - 0.5) * 1.4, 2.2 + 5.2 * r.x);
	vec3 at = from + way * (1.0 - pow(1.0 - age, 1.7)) * (0.75 + 0.5 * blow);
	at += vec3(sin(TIME * 1.5 + r.x * 30.0), 0.4 * sin(TIME * 1.1 + r.y * 30.0), cos(TIME * 1.2 + r.z * 30.0)) * 0.45 * age;
	at.y = max(0.12, at.y + lift * age * age * 4.0);
	seen = smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.55, 1.0, age)) * clamp(blow, 0.0, 1.0);
	pale = r.w;
	float wide = size * (0.55 + 0.9 * r.y) * (1.0 + soft * 2.2 * age);
	spark = step(0.001, send);
	if (send > 0.0) {
		float mine = clamp((send - r.y * 0.5) / 0.5, 0.0, 1.0);
		at = flight(r, mine);
		seen = smoothstep(0.0, 0.08, mine) * (1.0 - smoothstep(0.90, 1.0, mine));
		wide = mix(0.13, 0.36, r.x * r.x);
	}
	float spin = (TIME * (0.8 + r.x * 2.0) + r.z * 6.3) * step(long, 1.01);
	vec2 q = (UV - 0.5) * vec2(wide, wide * long);
	vec4 base = MODELVIEW_MATRIX * vec4(at, 1.0);
	if (send <= 0.0 && gather > 0.5) {
		vec2 run = (MODELVIEW_MATRIX * vec4(way, 0.0)).xy;
		spin = atan(run.x, -run.y);
		q = (UV - 0.5) * vec2(0.055, 0.30 + 0.75 * (1.0 - age)) * (0.6 + 0.8 * r.y);
		spark = 1.0;
	}
	if (send > 0.0) {
		// 날아가는 쪽으로 길게 늘어난 빛줄기
		float mine = clamp((send - r.y * 0.5) / 0.5, 0.0, 1.0);
		vec2 run = base.xy - (MODELVIEW_MATRIX * vec4(flight(r, max(0.0, mine - 0.09)), 1.0)).xy;
		spin = atan(run.x, -run.y);
		q.y *= 1.0 + 4.0 * length(run) / (0.6 + length(run)) * 1.6;
	}
	base.xyz -= normalize(base.xyz) * pull;
	POSITION = PROJECTION_MATRIX * (base + vec4(q.x * cos(spin) - q.y * sin(spin), q.x * sin(spin) + q.y * cos(spin), 0.0, 0.0));
}

void fragment() {
	vec3 glow = LINEAR4(hue).rgb;
	vec2 q = UV * 2.0 - 1.0;
	float puff = pow(max(0.0, 1.0 - dot(q, q)), 1.6) * 0.10;
	// 또렷한 조각: 저마다 다르게 이지러진 얇은 조각 (눈송이 · 잎 · 재)
	float turn = atan(q.y, q.x);
	float edge = 0.62 + 0.20 * sin(turn * 2.0 + pale * 40.0) + 0.13 * sin(turn * 5.0 + pale * 90.0);
	float flake = smoothstep(edge, edge - 0.30, length(q));
	// 빛나는 것(불티 · 금빛 먼지 · 눈)은 가장자리가 없는 빛점이다: 또렷하면 흰 종이 부스러기로 보인다
	flake = mix(flake * 0.75, 1.25 * pow(max(0.0, 1.0 - length(q)), 1.7), smoothstep(0.2, 0.6, shine));
	ALPHA = mix(mix(flake, puff, soft), min(1.0, 1.6 * pow(max(0.0, 1.0 - length(q)), 2.2)), spark) * seen;
	ALBEDO = mix(vec3(0.075, 0.070, 0.078) * (0.5 + 0.9 * pale) + glow * 0.14, mix(glow * 1.6 + 0.03, vec3(1.0), 0.16 * pale * pale), max(shine, spark));
	ALBEDO = TO_SCREEN(ALBEDO);
}
