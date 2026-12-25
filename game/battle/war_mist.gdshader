shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://core/screen_color.gdshaderinc"
#include "res://game/battle/field_wind.gdshaderinc"
// 낮은 곳에 고인 안개 (war_mist.gd): 두 겹의 결이 서로 다른 빠르기로 흘러 뭉쳤다 풀린다. 물 위는 비우고 기슭에 가장 짙다. 돌풍이 지나가면 찢겨 날아가고 곧 다시 고인다

uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;
uniform vec4 moon : source_color = vec4(0.62, 0.64, 0.82, 1.0);
uniform float thick = 0.44;
uniform float glow = 1.0;
varying vec2 ground;
varying float gale;

float lattice(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return texture(noise_lattice, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	gale = gust_at(ground);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	if (d > 1.0) { discard; }
	float blown = field_wind.w * 0.8;
	float broad = lattice(ground * vec2(0.20, 0.34) - vec2(TIME * 0.075 + blown * 0.20, 3.0));
	float fine = lattice(ground * vec2(0.52, 0.86) - vec2(TIME * 0.17 + blown * 0.52, TIME * 0.03));
	float puff = broad * 0.64 + fine * 0.36;
	float edge = smoothstep(1.0, 0.62, d) * mix(0.30, 1.0, smoothstep(0.10, 0.55, d));
	float cover = smoothstep(0.44, 0.86, puff) * edge * thick * (1.0 - 0.59 * gale);
	ALBEDO = LINEAR4(moon).rgb * (0.24 + 0.30 * puff) * glow;
	ALPHA = cover * COLOR.a;
	ALBEDO = TO_SCREEN(ALBEDO);
}
