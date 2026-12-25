shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://core/screen_color.gdshaderinc"

uniform float width_factor = 1.0;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	// A narrow contact patch under the plinth and a softer shadow cast down-right.
	vec2 foot = ground + vec2(0.0, 0.13);
	vec2 base = foot / (vec2(0.63, 0.34) * width_factor);
	float contact = 0.58 * (1.0 - smoothstep(0.07, 1.0, dot(base, base)));
	vec2 offset = foot - vec2(0.30, 0.22);
	vec2 cast_uv = vec2(dot(offset, vec2(0.8, 0.6)), dot(offset, vec2(-0.6, 0.8)));
	cast_uv /= vec2(0.70, 0.43 * width_factor);
	float shade = 0.24 * (1.0 - smoothstep(0.0, 1.0, dot(cast_uv, cast_uv)));
	ALBEDO = vec3(0.018, 0.011, 0.007);
	ALPHA = contact + (1.0 - contact) * shade;
	ALBEDO = TO_SCREEN(ALBEDO);
}
