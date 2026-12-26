shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://core/screen_color.gdshaderinc"

// 등불의 빛무리: VERTEX = 물건이 선 자리, UV2 = 등까지의 (옆, 위), COLOR.a = 반지름 / 4, UV = 네모 안의 자리
varying float phase;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	at.xy += UV2 + (UV * 2.0 - 1.0) * COLOR.a * 4.0;
	at.xyz *= 1.0 - 0.70 / max(1.0, -at.z);
	phase = VERTEX.x * 1.7 + VERTEX.z * 2.3;
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float core = exp(-d * d * 26.0);
	float soft = pow(max(0.0, 1.0 - d), 2.4);
	float breath = 0.92 + 0.05 * sin(TIME * 5.3 + phase) + 0.03 * sin(TIME * 11.7 + phase * 2.0);
	ALBEDO = COLOR.rgb * (soft * 0.62 + core * 0.95) * breath;
	ALBEDO = TO_SCREEN(ALBEDO);
}
