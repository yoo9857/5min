shader_type spatial;
// 틈 둘레의 갈라진 땅에서 낮게 들린 바위 (night_rift.gd): 저마다 다른 때에 뽑혀 올라 천천히 흔들리고(rise), 닫히면 도로 내려앉는다.
// 빛깔은 발밑의 땅과 같다: 땅의 바위와 같은 밝기로 그리고, 틈의 시대가 번지면 그 땅의 색이 함께 스민다 (grounds). 구멍의 빛은 아래와 안쪽 면에만 닿는다.
// VERTEX = 뿌리 자리(땅), UV2 = 그림의 모서리(m), COLOR = (차례, 높이, 난수, 1 = 돌 · 0 = 땅의 그림자)
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"

uniform sampler2D stones : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grounds : source_color, filter_linear_mipmap, repeat_disable;
uniform float view = 0.0;
uniform vec4 hue : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float rise = 0.0;
uniform float grow = 0.0;
uniform float glow = 1.0;
uniform float tallest = 1.5;
uniform float pull = 0.0;
varying float seen;
varying float solid;
varying vec2 part;
varying float inward;

void vertex() {
	float when = COLOR.r;
	float b = COLOR.b;
	solid = step(0.5, COLOR.a);
	float k = clamp((rise - when * 0.45) / 0.55, 0.0, 1.0);
	float up = k * (1.0 + 0.35 * sin(k * PI)) * (0.30 + 0.70 * COLOR.g) * tallest;
	up += k * 0.07 * sin(TIME * (0.7 + b * 0.5) + when * 20.0);
	seen = smoothstep(0.0, 0.16, k);
	float turn = (b - 0.5) * (0.4 + 0.12 * sin(TIME * 0.4 + when * 9.0)) * k;
	part = UV2;
	inward = VERTEX.x > 0.0 ? -1.0 : 1.0;
	vec2 corner = vec2(UV2.x * cos(turn) - UV2.y * sin(turn), UV2.x * sin(turn) + UV2.y * cos(turn));
	if (solid > 0.5) {
		vec4 base = MODELVIEW_MATRIX * vec4(VERTEX + vec3(0.0, up, 0.0), 1.0);
		base.xyz -= normalize(base.xyz) * pull;
		POSITION = PROJECTION_MATRIX * (base + vec4(corner, 0.0, 0.0));
	} else {
		seen *= 0.60 * clamp(1.15 - up * 0.35, 0.3, 1.0);
		POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX + vec3(UV2.x, 0.03, UV2.y * 0.6), 1.0));
	}
}

void fragment() {
	vec3 tone = LINEAR4(hue).rgb;
	if (solid > 0.5) {
		vec4 art = LINEAR4(texture(stones, UV));
		vec2 cell = (vec2(mod(view, 3.0), floor(view / 3.0)) + 0.5) / vec2(3.0, 2.0);
		vec3 soil = LINEAR4(textureLod(grounds, cell, 7.0)).rgb;
		float light = dot(art.rgb, vec3(0.33));
		vec3 rock = mix(art.rgb, soil * light / max(dot(soil, vec3(0.33)), 0.02), 0.50 * smoothstep(0.1, 0.6, grow));
		float under = smoothstep(0.15, -0.45, part.y + part.x * inward * -0.35);
		ALBEDO = rock * (0.95 + tone * 3.2 * under * glow);
		ALPHA = art.a * seen;
	} else {
		vec2 q = UV * 2.0 - 1.0;
		ALBEDO = vec3(0.0);
		ALPHA = smoothstep(1.0, 0.25, length(q)) * seen;
	}
	ALBEDO = TO_SCREEN(ALBEDO);
}
