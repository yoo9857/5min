shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

void vertex() {
	vec4 center = VIEW_MATRIX * MODEL_MATRIX[3];
	POSITION = PROJECTION_MATRIX * (center + vec4(VERTEX.xy, 0.0, 0.0));
}

void fragment() {
	float y = 1.0 - UV.y;
	float spread = 0.113 + 0.16 * y;
	float x = (UV.x - 0.5) / spread;
	if (abs(x) > 1.48) { discard; }
	float edge = 1.0 - smoothstep(0.84, 1.48, abs(x));
	float streak = pow(max(0.0, cos(x * 15.2 + 0.33 * sin(y * 7.0 - TIME * 3.0))), 12.0);
	float braid = sin(y * 9.8 - TIME * 2.6) * 0.87;
	float strand = 1.0 - smoothstep(0.003, 0.046, abs(abs(x) - abs(braid)));
	float spark = pow(max(0.0, cos(24.0 * y - TIME * 6.2 + 3.0 * x)), 8.0);
	float rise = smoothstep(0.0, 0.28, y) * (1.0 - smoothstep(0.74, 1.0, y));
	ALBEDO = mix(vec3(0.13, 0.84, 1.07), vec3(1.64, 1.12, 0.37), min(1.0, strand + 0.37 * streak + 0.31 * y));
	ALPHA = clamp((0.22 + 0.56 * exp(-abs(x) * 3.4) + 0.45 * streak + 0.74 * strand + 0.72 * spark * streak) * edge * rise, 0.0, 1.0);
	ALBEDO = TO_SCREEN(ALBEDO);
}
