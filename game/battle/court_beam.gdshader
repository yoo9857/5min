shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// 무너진 틈으로 드는 햇살: UV.y = 0 위(틈) → 1 바닥, UV.x = 빛줄기의 폭
uniform vec4 paint : source_color = vec4(1.0, 0.82, 0.48, 1.0);
uniform float power = 0.55;
uniform sampler2D noise_lattice : hint_default_black, filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return texture(noise_lattice, (i + u + 0.5) / vec2(textureSize(noise_lattice, 0))).r;
}

void fragment() {
	float side = smoothstep(0.0, 0.26, UV.x) * smoothstep(1.0, 0.70, UV.x);
	float along = smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.45, UV.y);
	float rays = 0.55 + 0.62 * noise(vec2(UV.x * 9.0 + 3.0, TIME * 0.10)) * noise(vec2(UV.x * 21.0, TIME * 0.17 + 5.0)) * 1.8;
	float dust = smoothstep(0.80, 0.93, noise(vec2(UV.x * 34.0 + TIME * 0.12, UV.y * 46.0 - TIME * 0.35)));
	ALBEDO = LINEAR4(paint).rgb * power * (rays + dust * 0.8);
	ALPHA = side * along;
	ALBEDO = TO_SCREEN(ALBEDO);
}
