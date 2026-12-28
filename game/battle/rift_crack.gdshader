shader_type spatial;
// 허공이 유리처럼 깨져 가는 장면 (night_rift.gd): 땅에서 하늘로 큰 금이 치솟고, 부딪힌 자리에서 살이 번지며 빛이 샌다. 유리 조각은 rift_pane.gdshader 가 그린다. 갈라지는 동안과 닫힌 직후에만 켠다.
// cracks 는 값이 든 그림이다 (tools/art/gen_rift.py cracks): R = 조각이 갈라져 나오는 때, G = 금이 닿는 때, B = 조각의 번호, A = 금까지의 거리.
// reach = 금이 뻗은 몫, pulse = 방금 금이 간 번쩍임, swell = 안에서 밀어내는 힘, flown = 틈이 찢어진 뒤의 초(충격이 지나간 자리의 금은 조각과 함께 사라진다)
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/rift_hole.gdshaderinc"

uniform sampler2D cracks : filter_linear_mipmap, repeat_disable;
uniform sampler2D worlds : source_color, filter_linear_mipmap, repeat_disable;
uniform float view = 0.0;
uniform float views = 6.0;
uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float reach = 0.0;
uniform float pulse = 0.0;
uniform float swell = 0.0;
uniform float spread = 0.0;
uniform float flown = 0.0;
uniform float light = 1.0;
// 판의 크기(칸) · 바닥 아래로 내려간 몫 · 구멍 판의 크기와 가운데 높이
uniform float board = 8.8;
uniform float foot = 0.4;
uniform vec2 pane = vec2(6.1, 7.2);
uniform float middle = 3.384;
uniform float pull = 0.0;
varying vec2 look;

void vertex() {
	vec4 base = VIEW_MATRIX * MODEL_MATRIX[3];
	base.xyz -= normalize(base.xyz) * pull;
	look = clamp((INV_VIEW_MATRIX[3].xz - MODEL_MATRIX[3].xz) * 0.03, vec2(-0.6), vec2(0.6));
	POSITION = PROJECTION_MATRIX * (base + vec4(VERTEX.xy, 0.0, 0.0));
}

float gap(float a) {
	return a * 72.0 - 8.0;
}

void fragment() {
	vec3 glow = LINEAR4(hue).rgb;
	vec2 p = vec2((UV.x - 0.5) * board, (1.0 - UV.y) * board - foot);
	vec2 heart = vec2(0.0, middle + HEART * pane.y * 0.5);
	vec2 from = p - heart;
	float far = length(from);
	float near = exp(-far * far * 0.30);
	// 안에서 밀면 부딪힌 자리가 눈앞으로 부풀어 오른다
	vec2 at = UV - vec2(from.x, -from.y) / board * swell * 0.13 * near;
	// 큰 금은 전기처럼 떤다
	float buzz = floor(TIME * 24.0);
	at.x += tear(p.y, 3.2, floor(hash(buzz) * 80.0)) * (0.006 + 0.010 * max(pulse, swell)) * exp(-abs(p.x) * 2.6) * light * step(flown, 0.02);
	vec4 map = texture(cracks, at);
	float away = gap(map.a);
	float soft = max(0.7, fwidth(at.x) * 1024.0);
	float age = reach - map.g;
	float lit = smoothstep(0.0, 0.012, age);
	float hot = lit * exp(-max(age, 0.0) * 13.0) * (0.25 + 0.85 * pulse);
	// 금은 머리카락처럼 왔다가 벌어진다
	float gape = mix(-1.6, 0.5, smoothstep(0.0, 0.30, age)) + swell * 3.0 * near + 0.3 * pulse * near;
	float line = smoothstep(0.55 * soft, -0.75 * soft, away - gape + 0.25 * soft) * lit;
	float deep = smoothstep(-0.8, -4.5, away - gape) * lit;
	float halo = exp(-max(away - gape, 0.0) / (3.0 + 7.0 * swell * near)) * lit;

	vec2 beyond = clamp(vec2(0.5 + from.x * 0.13, 0.52 - from.y * 0.10) + look * vec2(-0.30, 0.10), vec2(0.03), vec2(0.97));
	vec3 scene = LINEAR4(textureLod(worlds, vec2((view + beyond.x) / views, beyond.y), 0.6)).rgb;

	// 금마다 새는 빛줄기: 부딪힌 자리에서 바깥으로 길게 번진다
	float shaft = 0.0;
	vec2 toward = vec2(-from.x, from.y) / board * 0.080;
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float strength = exp(-far * 0.42) * (0.10 + 1.5 * swell + 0.5 * pulse) * light;
	for (float k = 0.0; k < 5.5 && strength > 0.03; k += 1.0) {
		vec4 q = textureLod(cracks, at + toward * (k + 0.5 * grain), 3.0);
		shaft += exp(-max(gap(q.a), 0.0) / 4.0) * smoothstep(0.0, 0.05, reach - q.g) * (1.0 - k / 6.5);
	}
	float turn = atan(from.y, from.x);
	shaft *= 0.26 * (0.55 + 0.45 * sin(turn * 11.0 + TIME * 1.1) * sin(turn * 5.0 - TIME * 0.7)) * strength;

	// 큰 금을 타고 튀는 벼락: 한 초에 열다섯 번 다른 길로, 금이 막 간 순간과 안에서 밀 때 세차다
	float bolt = 0.0;
	float tick = floor(TIME * 15.0);
	float top = 8.0 * pow(clamp(reach / 0.30, 0.0, 1.0), 1.25);
	for (float k = 0.0; k < 2.5 && abs(p.x) < 1.9 && flown < 0.12; k += 1.0) {
		float salt = floor(hash(tick + k * 37.0 + 5.0) * 90.0);
		float live = step(0.42 - 0.40 * max(pulse, swell), hash(tick * 1.7 + k * 13.0));
		float path = tear(p.y, 0.9, salt) * 1.5 + tear(p.y, 2.6, salt + 9.0) * 0.55 + tear(p.y, 8.0, salt + 21.0) * 0.20;
		float off = abs(p.x - path * (0.25 + 0.75 * sin(clamp(p.y / 8.0, 0.0, 1.0) * PI)) * (0.45 + 0.45 * k));
		bolt += live * (exp(-off * 42.0) + 0.13 * exp(-off * 6.0)) * (1.0 - 0.25 * k);
	}
	bolt *= smoothstep(top, top - 0.5, p.y) * smoothstep(-0.15, 0.10, p.y) * (0.48 + 0.62 * pulse + 0.6 * swell) * light * step(flown, 0.12);
	bolt = clamp(bolt, 0.0, 1.0);

	// 벌어진 구멍 안과 이미 떨어져 나간 자리는 비운다
	vec2 q = vec2(p.x / (pane.x * 0.5), (p.y - middle) / (pane.y * 0.5));
	float hole = smoothstep(-0.02, 0.04, abs(q.x) - hole_width(q.y) * torn(spread, q.y, 0.0));
	// 충격이 훑고 지나가며 금이 한 번 하얗게 타고 사라진다
	float hit = flown * 30.0 - far;
	float stay = mix(1.0, hole * (1.0 - smoothstep(0.0, 1.6, hit)), step(0.001, flown));
	hot = max(hot, lit * step(0.001, flown) * exp(-abs(hit) * 1.6) * light);

	// 막 간 금은 하얗게 뜨겁고, 지난 금은 그 시대의 빛깔로 식는다. 깊게 벌어진 금만 계속 밝다
	// 빛의 맥박이 땅에서 하늘로, 살을 따라 바깥으로 쉬지 않고 흐른다
	float beat = 0.62 * pow(0.5 + 0.5 * sin(map.g * 34.0 - TIME * 12.0), 5.0) + 0.38 * pow(0.5 + 0.5 * sin(map.g * 71.0 - TIME * 19.0 + 1.3), 7.0);
	float bright = 0.36 + 0.45 * deep + 1.5 * beat * light + 2.2 * hot + (1.1 * swell * near + 0.12 * pulse) * light;
	vec3 inside = mix(glow * 1.35 + 0.14, vec3(1.0) + glow * 0.5, clamp(hot * 1.4 + swell * near + 0.6 * beat * beat, 0.0, 1.0));
	inside *= bright;
	float aura = clamp(halo * (0.05 + 0.28 * beat * light + 0.75 * hot + (0.45 * swell * near + 0.06 * pulse) * light) + shaft, 0.0, 1.0);
	vec3 shine = glow * 1.6 + 0.10;
	line *= clamp(0.55 + 0.45 * deep + 0.5 * beat + hot + swell * near + 0.1 * pulse, 0.0, 1.0);
	vec3 paint = shine;
	float cover = aura;
	paint = mix(paint, inside, line / max(line + cover * (1.0 - line), 0.001));
	cover = line + cover * (1.0 - line);
	paint = mix(paint, glow * 1.5 + 0.12 + 0.95 * bolt * bolt, bolt / max(bolt + cover * (1.0 - bolt), 0.001));
	cover = bolt + cover * (1.0 - bolt);
	ALBEDO = paint;
	ALPHA = clamp(cover, 0.0, 1.0) * stay;
	ALBEDO = TO_SCREEN(ALBEDO);
}
